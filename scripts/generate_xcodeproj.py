#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Z30Mate Xcode App 工程生成器（Windows 可运行，仅依赖 Python 标准库）。

用法：
    python3 scripts/generate_xcodeproj.py                 # 生成工程
    python3 scripts/generate_xcodeproj.py --check         # 只校验已生成的 pbxproj
    python3 scripts/generate_xcodeproj.py --root <路径>    # 指定项目根目录

设计约定（与 docs/XCODE_PROJECT_SETUP.md 一致）：
  * TARGET = SCHEME = Z30Mate；productType = com.apple.product-type.application。
  * 全部 83 个 .swift 注册为 PBXFileReference（工程里可见、不漏文件）。
  * 其中 76 个 App 源码进入 Sources build phase；Package.swift 与 6 个
    Z30CoreTests/*.swift 只注册引用、不进 Sources：
      - Package.swift 含 import PackageDescription，编进 App 必失败；
      - 测试文件含 @testable import Z30Core，App target 没有 Z30Core 模块。
    这两类文件仍归 SPM Package.swift 管理，M1/M2 Mac 上用 swift test 跑。
  * EXIFKit exact 0.1.0 以 SPM 依赖挂到 App target（Frameworks phase 有产物引用）。
  * 不写任何 entitlement；未签名编译由 CI 传 CODE_SIGNING_ALLOWED=NO 完成。
  * 所有 ID 由稳定 key 的 sha1 前 24 位派生 -> 重复运行输出字节一致，git 无 diff 噪音。
"""

from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
import zlib
from pathlib import Path

# ---------------------------------------------------------------- constants --
TARGET = "Z30Mate"
BUNDLE_ID = "com.example.z30mate"
MARKETING_VERSION = "1.1.0"
CURRENT_PROJECT_VERSION = "1"
DEPLOYMENT_TARGET = "17.0"
EXIFKIT_URL = "https://github.com/injekim/EXIFKit.git"
EXIFKIT_VERSION = "0.1.0"
SPM_PRODUCT = "EXIFKit"
SRC_FOLDER = "Z30Mate"
PROJECT_NAME = "Z30MateApp"
XCODEPROJ = PROJECT_NAME + ".xcodeproj"
LAST_UPGRADE = "1500"   # Xcode 15
OBJ_VERSION = 56        # Xcode 14+，支持 XCRemoteSwiftPackageReference

# 测试目录与 SPM manifest：只做引用，不进 App 编译
SPM_ONLY_DIRS = {"Z30CoreTests"}
SPM_ONLY_FILES = {"Package.swift"}

# 不作为目录递归展开的资源目录
ASSET_DIRS = {"Assets.xcassets"}

FILE_TYPES = {
    ".swift": "sourcecode.swift",
    ".json": "text.json",
    ".plist": "text.plist.xml",
    ".xcprivacy": "text.plist.xml",
    ".txt": "text",
}


# ------------------------------------------------------------------- helpers --
def oid(key: str) -> str:
    """24 位大写十六进制稳定 ID。"""
    return hashlib.sha1(("z30mate|xcodeproj|" + key).encode("utf-8")).hexdigest()[:24].upper()


def q(value: str) -> str:
    """pbxproj 字符串：含特殊字符时加双引号。"""
    safe = set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_./:+-")
    if value and all(ch in safe for ch in value):
        return value
    return '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'


def png_chunk(tag: bytes, data: bytes) -> bytes:
    body = tag + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def write_solid_png(path: Path, width: int, height: int, rgba: bytes) -> None:
    """纯标准库生成单色 PNG（无第三方素材），占位 AppIcon。"""
    sig = b"\x89PNG\r\n\x1a\n"
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)  # 8bit RGBA
    scanline = b"\x00" + rgba * width
    raw = scanline * height
    payload = (
        sig
        + png_chunk(b"IHDR", ihdr)
        + png_chunk(b"IDAT", zlib.compress(raw, 9))
        + png_chunk(b"IEND", b"")
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(payload)


# ------------------------------------------------------------- file discovery --
def discover(src_root: Path):
    """返回 (全部 swift 相对路径, app 源码相对路径, 其它需引用的文件相对路径)。"""
    all_swift: list[str] = []
    for p in src_root.rglob("*.swift"):
        rel = p.relative_to(src_root).as_posix()
        all_swift.append(rel)
    all_swift.sort()

    app_sources: list[str] = []
    for rel in all_swift:
        parts = rel.split("/")
        if parts[0] in SPM_ONLY_DIRS or rel in SPM_ONLY_FILES:
            continue
        app_sources.append(rel)
    app_sources.sort()

    others: list[str] = []
    for p in src_root.rglob("*"):
        if not p.is_file():
            continue
        if p.suffix == ".swift":
            continue
        # Assets.xcassets 内部文件不逐个引用，只引用目录本身
        rel = p.relative_to(src_root).as_posix()
        if any(rel.startswith(d + "/") for d in ASSET_DIRS):
            continue
        others.append(rel)
    others.sort()

    # Assets.xcassets 作为 folder.assetcatalog 单独引用（若存在）
    if (src_root / "Assets.xcassets").is_dir():
        others.append("Assets.xcassets")
        others.sort()

    return all_swift, app_sources, others


def build_tree(paths: list[str]):
    """把相对路径列表构造成 {目录名: 子树, 文件名: None} 的嵌套字典。"""
    tree: dict = {}
    for rel in paths:
        parts = rel.split("/")
        node = tree
        for seg in parts[:-1]:
            child = node.get(seg)
            if child is None:
                child = {}
                node[seg] = child
            node = child
        node[parts[-1]] = None
    return tree


# --------------------------------------------------------------- id registry --
class IDs:
    def __init__(self, app_sources, all_swift, others):
        self.project = oid("project")
        self.target = oid("target:" + TARGET)
        self.app_ref = oid("file:product:" + TARGET + ".app")
        self.main_group = oid("group:root")
        self.src_group = oid("group:src:" + SRC_FOLDER)
        self.products_group = oid("group:products")
        self.src_phase = oid("phase:sources")
        self.frameworks_phase = oid("phase:frameworks")
        self.resources_phase = oid("phase:resources")
        self.proj_cfg_list = oid("configlist:project")
        self.target_cfg_list = oid("configlist:target")
        self.proj_debug = oid("config:project:Debug")
        self.proj_release = oid("config:project:Release")
        self.target_debug = oid("config:target:Debug")
        self.target_release = oid("config:target:Release")
        self.spm_remote = oid("spm:remote:" + SPM_PRODUCT)
        self.spm_product = oid("spm:product:" + SPM_PRODUCT)
        self.spm_build = oid("build:spm:" + SPM_PRODUCT)

        self.swift_ref = {rel: oid("file:swift:" + rel) for rel in all_swift}
        self.other_ref = {rel: oid("file:other:" + rel) for rel in others}
        self.source_build = {rel: oid("build:src:" + rel) for rel in app_sources}

        # 需要进 Copy Bundle Resources 的文件
        self.resource_rels = sorted(
            rel for rel in others
            if rel.startswith("Data/")
            or rel.endswith("PrivacyInfo.xcprivacy")
            or rel.endswith("THIRD_PARTY_LICENSES.txt")
            or rel == "Assets.xcassets"
        )
        self.resource_build = {rel: oid("build:res:" + rel) for rel in self.resource_rels}


# --------------------------------------------------------------- pbx sections --
def render_group(ids, tree, group_id, group_name=None, group_path=None, comment=None,
                 path_prefix=""):
    """递归渲染一个 PBXGroup，返回该 group 的文本块。

    path_prefix 是当前 group 相对源码根的完整路径，用于：
      1) 生成不冲突的 group ID（五个 Features/*/Views 同名不能共 ID）；
      2) 用完整相对路径查 PBXFileReference（basename 查不到）。
    """
    children = []
    blocks = []

    dirs = sorted(k for k, v in tree.items() if v is not None)
    files = sorted(k for k, v in tree.items() if v is None)

    for name in dirs:
        child_prefix = (path_prefix + "/" + name) if path_prefix else name
        child_id = oid("group:node:" + child_prefix)
        children.append((child_id, name))
        blocks.append(render_group(
            ids, tree[name], child_id, group_name=name, group_path=name,
            path_prefix=child_prefix))

    for name in files:
        rel = (path_prefix + "/" + name) if path_prefix else name
        ref_id = ids.swift_ref.get(rel) or ids.other_ref.get(rel)
        if ref_id is None:
            continue
        note = ""
        if name in SPM_ONLY_FILES:
            note = " (SPM only)"
        elif name.startswith("Z30CoreTests/"):
            note = " (SPM test, not in app target)"
        children.append((ref_id, name + note))

    lines = [f"\t\t{group_id} /* {comment or group_name or 'Group'} */ = {{"]
    lines.append("\t\t\tisa = PBXGroup;")
    lines.append("\t\t\tchildren = (")
    for cid, cname in children:
        lines.append(f"\t\t\t\t{cid} /* {cname} */,")
    lines.append("\t\t\t);")
    if group_name:
        lines.append(f"\t\t\tname = {q(group_name)};")
    if group_path:
        lines.append(f"\t\t\tpath = {q(group_path)};")
    lines.append('\t\t\tsourceTree = "<group>";')
    lines.append("\t\t};")
    return "\n".join(blocks) + "\n" + "\n".join(lines)


def render_pbxproj(ids, all_swift, app_sources, others):
    out = []
    add = out.append

    add("// !$*UTF8*$!")
    add("{")
    add("\tarchiveVersion = 1;")
    add("\tclasses = {")
    add("\t};")
    add(f"\tobjectVersion = {OBJ_VERSION};")
    add("\tobjects = {")
    add("")

    # ---- PBXBuildFile ----
    add("/* Begin PBXBuildFile section */")
    for rel in app_sources:
        bid = ids.source_build[rel]
        rid = ids.swift_ref[rel]
        name = rel.split("/")[-1]
        add(f"\t\t{bid} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {rid} /* {name} */; }};")
    for rel in ids.resource_rels:
        bid = ids.resource_build[rel]
        rid = ids.other_ref[rel]
        name = rel.split("/")[-1]
        add(f"\t\t{bid} /* {name} in Resources */ = {{isa = PBXBuildFile; fileRef = {rid} /* {name} */; }};")
    add("\t\t{} /* {} in Frameworks */ = {{isa = PBXBuildFile; productRef = {} /* {} */; }};".format(
        ids.spm_build, SPM_PRODUCT, ids.spm_product, SPM_PRODUCT))
    add("/* End PBXBuildFile section */")
    add("")

    # ---- PBXFileReference ----
    add("/* Begin PBXFileReference section */")
    for rel in all_swift:
        rid = ids.swift_ref[rel]
        name = rel.split("/")[-1]
        ftype = FILE_TYPES.get(Path(rel).suffix.lower(), "sourcecode.swift")
        note = ""
        if rel in SPM_ONLY_FILES:
            note = " (SPM only)"
        elif rel.startswith("Z30CoreTests/"):
            note = " (SPM test, not in app target)"
        add("\t\t{} /* {}{} */ = {{isa = PBXFileReference; lastKnownFileType = {}; path = {}; sourceTree = \"<group>\"; }};".format(
            rid, name, note, ftype, q(name)))
    for rel in sorted(set(others) - set(ids.resource_rels)):
        rid = ids.other_ref[rel]
        name = rel.split("/")[-1]
        if rel == "Assets.xcassets":
            ftype = "folder.assetcatalog"
        else:
            ftype = FILE_TYPES.get(Path(rel).suffix.lower(), "text")
        add("\t\t{} /* {} */ = {{isa = PBXFileReference; lastKnownFileType = {}; path = {}; sourceTree = \"<group>\"; }};".format(
            rid, name, ftype, q(name)))
    for rel in ids.resource_rels:
        rid = ids.other_ref[rel]
        name = rel.split("/")[-1]
        ftype = "folder.assetcatalog" if rel == "Assets.xcassets" else FILE_TYPES.get(Path(rel).suffix.lower(), "text")
        add("\t\t{} /* {} */ = {{isa = PBXFileReference; lastKnownFileType = {}; path = {}; sourceTree = \"<group>\"; }};".format(
            rid, name, ftype, q(name)))
    add("\t\t{} /* {}.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = {}.app; sourceTree = BUILT_PRODUCTS_DIR; }};".format(
        ids.app_ref, TARGET, TARGET))
    add("/* End PBXFileReference section */")
    add("")

    # ---- PBXFrameworksBuildPhase ----
    add("/* Begin PBXFrameworksBuildPhase section */")
    add("\t\t{} /* Frameworks */ = {{".format(ids.frameworks_phase))
    add("\t\t\tisa = PBXFrameworksBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    add("\t\t\t\t{} /* {} in Frameworks */,".format(ids.spm_build, SPM_PRODUCT))
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXFrameworksBuildPhase section */")
    add("")

    # ---- PBXGroup ----
    add("/* Begin PBXGroup section */")
    # 根组
    add("\t\t{} = {{".format(ids.main_group))
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add("\t\t\t\t{} /* {} */,".format(ids.src_group, SRC_FOLDER))
    add("\t\t\t\t{} /* Products */,".format(ids.products_group))
    add("\t\t\t);")
    add('\t\t\tsourceTree = "<group>";')
    add("\t\t};")
    # 源码组（递归）
    all_grouped = all_swift + [r for r in others if r != "Assets.xcassets"] + (
        ["Assets.xcassets"] if "Assets.xcassets" in others else [])
    tree = build_tree(sorted(set(all_grouped)))
    add(render_group(ids, tree, ids.src_group, group_name=SRC_FOLDER, group_path=SRC_FOLDER,
                     comment=SRC_FOLDER + " (sources + resources)"))
    # Products 组
    add("\t\t{} /* Products */ = {{".format(ids.products_group))
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add("\t\t\t\t{} /* {}.app */,".format(ids.app_ref, TARGET))
    add("\t\t\t);")
    add("\t\t\tname = Products;")
    add('\t\t\tsourceTree = "<group>";')
    add("\t\t};")
    add("/* End PBXGroup section */")
    add("")

    # ---- PBXNativeTarget ----
    add("/* Begin PBXNativeTarget section */")
    add("\t\t{} /* {} */ = {{".format(ids.target, TARGET))
    add("\t\t\tisa = PBXNativeTarget;")
    add("\t\t\tbuildConfigurationList = {} /* Build configuration list for PBXNativeTarget \"{}\" */;".format(
        ids.target_cfg_list, TARGET))
    add("\t\t\tbuildPhases = (")
    add("\t\t\t\t{} /* Sources */,".format(ids.src_phase))
    add("\t\t\t\t{} /* Frameworks */,".format(ids.frameworks_phase))
    add("\t\t\t\t{} /* Resources */,".format(ids.resources_phase))
    add("\t\t\t);")
    add("\t\t\tbuildRules = (")
    add("\t\t\t);")
    add("\t\t\tdependencies = (")
    add("\t\t\t);")
    add("\t\t\tname = {};".format(TARGET))
    add("\t\t\tpackageProductDependencies = (")
    add("\t\t\t\t{} /* {} */,".format(ids.spm_product, SPM_PRODUCT))
    add("\t\t\t);")
    add("\t\t\tproductName = {};".format(TARGET))
    add("\t\t\tproductReference = {} /* {}.app */;".format(ids.app_ref, TARGET))
    add('\t\t\tproductType = "com.apple.product-type.application";')
    add("\t\t};")
    add("/* End PBXNativeTarget section */")
    add("")

    # ---- PBXProject ----
    add("/* Begin PBXProject section */")
    add("\t\t{} /* Project object */ = {{".format(ids.project))
    add("\t\t\tisa = PBXProject;")
    add("\t\t\tattributes = {")
    add("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
    add("\t\t\t\tLastUpgradeCheck = {};".format(LAST_UPGRADE))
    add("\t\t\t\tTargetAttributes = {")
    add("\t\t\t\t\t{} = {{".format(ids.target))
    add("\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;")
    add("\t\t\t\t\t};")
    add("\t\t\t\t};")
    add("\t\t\t};")
    add("\t\t\tbuildConfigurationList = {} /* Build configuration list for PBXProject \"{}\" */;".format(
        ids.proj_cfg_list, PROJECT_NAME))
    add('\t\t\tcompatibilityVersion = "Xcode 14.0";')
    add("\t\t\tdevelopmentRegion = en;")
    add("\t\t\thasScannedForEncodings = 0;")
    add("\t\t\tknownRegions = (")
    add("\t\t\t\ten,")
    add("\t\t\t\tBase,")
    add("\t\t\t);")
    add("\t\t\tmainGroup = {};".format(ids.main_group))
    add("\t\t\tpackageReferences = (")
    add("\t\t\t\t{} /* XCRemoteSwiftPackageReference \"{}\" */,".format(ids.spm_remote, SPM_PRODUCT))
    add("\t\t\t);")
    add("\t\t\tproductRefGroup = {} /* Products */;".format(ids.products_group))
    add('\t\t\tprojectDirPath = "";')
    add('\t\t\tprojectRoot = "";')
    add("\t\t\ttargets = (")
    add("\t\t\t\t{} /* {} */,".format(ids.target, TARGET))
    add("\t\t\t);")
    add("\t\t};")
    add("/* End PBXProject section */")
    add("")

    # ---- PBXResourcesBuildPhase ----
    add("/* Begin PBXResourcesBuildPhase section */")
    add("\t\t{} /* Resources */ = {{".format(ids.resources_phase))
    add("\t\t\tisa = PBXResourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    for rel in ids.resource_rels:
        name = rel.split("/")[-1]
        add("\t\t\t\t{} /* {} in Resources */,".format(ids.resource_build[rel], name))
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXResourcesBuildPhase section */")
    add("")

    # ---- PBXSourcesBuildPhase ----
    add("/* Begin PBXSourcesBuildPhase section */")
    add("\t\t{} /* Sources */ = {{".format(ids.src_phase))
    add("\t\t\tisa = PBXSourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    for rel in app_sources:
        name = rel.split("/")[-1]
        add("\t\t\t\t{} /* {} in Sources */,".format(ids.source_build[rel], name))
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXSourcesBuildPhase section */")
    add("")

    # ---- XCBuildConfiguration ----
    add("/* Begin XCBuildConfiguration section */")
    proj_common = [
        "ALWAYS_SEARCH_USER_PATHS = NO;",
        "CLANG_ANALYZER_NONNULL = YES;",
        "CLANG_ENABLE_MODULES = YES;",
        "CLANG_ENABLE_OBJC_ARC = YES;",
        "COPY_PHASE_STRIP = NO;",
        "ENABLE_STRICT_OBJC_MSGSEND = YES;",
        "GCC_C_LANGUAGE_STANDARD = gnu17;",
        "GCC_NO_COMMON_BLOCKS = YES;",
        "IPHONEOS_DEPLOYMENT_TARGET = {};".format(DEPLOYMENT_TARGET),
        "SDKROOT = iphoneos;",
        "SWIFT_STRICT_CONCURRENCY = minimal;",
        "SWIFT_VERSION = 5.0;",
    ]
    proj_debug_extra = [
        "DEBUG_INFORMATION_FORMAT = dwarf;",
        "ENABLE_TESTABILITY = YES;",
        "GCC_OPTIMIZATION_LEVEL = 0;",
        "ONLY_ACTIVE_ARCH = YES;",
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;",
        'SWIFT_OPTIMIZATION_LEVEL = "-Onone";',
    ]
    proj_release_extra = [
        'DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";',
        "ENABLE_NS_ASSERTIONS = NO;",
        "SWIFT_COMPILATION_MODE = wholemodule;",
        'SWIFT_OPTIMIZATION_LEVEL = "-O";',
        "VALIDATE_PRODUCT = YES;",
    ]
    target_common = [
        "ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;",
        # 未签名：不设 CODE_SIGN_ENTITLEMENTS / PROVISIONING_PROFILE / DEVELOPMENT_TEAM 值
        'CODE_SIGN_IDENTITY = "";',
        "CODE_SIGN_STYLE = Manual;",
        "CURRENT_PROJECT_VERSION = {};".format(CURRENT_PROJECT_VERSION),
        'DEVELOPMENT_TEAM = "";',
        "GENERATE_INFOPLIST_FILE = NO;",
        "INFOPLIST_FILE = {}/Info.plist;".format(SRC_FOLDER),
        "IPHONEOS_DEPLOYMENT_TARGET = {};".format(DEPLOYMENT_TARGET),
        "LD_RUNPATH_SEARCH_PATHS = (",
        '\t\t\t\t\t"$(inherited)",',
        '\t\t\t\t\t"@executable_path/Frameworks",',
        '\t\t\t\t);',
        "MARKETING_VERSION = {};".format(MARKETING_VERSION),
        "PRODUCT_BUNDLE_IDENTIFIER = {};".format(BUNDLE_ID),
        'PRODUCT_NAME = "$(TARGET_NAME)";',
        'SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";',
        "SWIFT_EMIT_LOC_STRINGS = YES;",
        "SWIFT_STRICT_CONCURRENCY = minimal;",
        "SWIFT_VERSION = 5.0;",
        'TARGETED_DEVICE_FAMILY = "1,2";',
    ]
    target_debug_extra = [
        "ONLY_ACTIVE_ARCH = YES;",
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;",
        'SWIFT_OPTIMIZATION_LEVEL = "-Onone";',
    ]
    target_release_extra = [
        "SWIFT_COMPILATION_MODE = wholemodule;",
        'SWIFT_OPTIMIZATION_LEVEL = "-O";',
    ]

    def cfg_block(cfg_id, name, settings):
        lines = ["\t\t{} /* {} */ = {{".format(cfg_id, name),
                 "\t\t\tisa = XCBuildConfiguration;",
                 "\t\t\tbuildSettings = {"]
        for s in settings:
            if "\n" in s:
                lines.append(s)
            elif s.startswith("\t"):
                lines.append(s)
            else:
                lines.append("\t\t\t\t" + s)
        lines.append("\t\t\t};")
        lines.append("\t\t\tname = {};".format(name))
        lines.append("\t\t};")
        return "\n".join(lines)

    add(cfg_block(ids.proj_debug, "Debug", proj_common + proj_debug_extra))
    add(cfg_block(ids.proj_release, "Release", proj_common + proj_release_extra))
    add(cfg_block(ids.target_debug, "Debug", target_common + target_debug_extra))
    add(cfg_block(ids.target_release, "Release", target_common + target_release_extra))
    add("/* End XCBuildConfiguration section */")
    add("")

    # ---- XCConfigurationList ----
    add("/* Begin XCConfigurationList section */")
    for list_id, cfg_a, cfg_b, label in [
        (ids.proj_cfg_list, ids.proj_debug, ids.proj_release, "PBXProject " + PROJECT_NAME),
        (ids.target_cfg_list, ids.target_debug, ids.target_release, "PBXNativeTarget " + TARGET),
    ]:
        add("\t\t{} /* Build configuration list for {} */ = {{".format(list_id, label))
        add("\t\t\tisa = XCConfigurationList;")
        add("\t\t\tbuildConfigurations = (")
        add("\t\t\t\t{} /* Debug */,".format(cfg_a))
        add("\t\t\t\t{} /* Release */,".format(cfg_b))
        add("\t\t\t);")
        add("\t\t\tdefaultConfigurationIsVisible = 0;")
        add("\t\t\tdefaultConfigurationName = Release;")
        add("\t\t};")
    add("/* End XCConfigurationList section */")
    add("")

    # ---- XCRemoteSwiftPackageReference ----
    add("/* Begin XCRemoteSwiftPackageReference section */")
    add("\t\t{} /* XCRemoteSwiftPackageReference \"{}\" */ = {{".format(ids.spm_remote, SPM_PRODUCT))
    add("\t\t\tisa = XCRemoteSwiftPackageReference;")
    add('\t\t\trepositoryURL = "{}";'.format(EXIFKIT_URL))
    add("\t\t\trequirement = {")
    add("\t\t\t\tkind = exactVersion;")
    add("\t\t\t\tversion = {};".format(q(EXIFKIT_VERSION)))
    add("\t\t\t};")
    add("\t\t};")
    add("/* End XCRemoteSwiftPackageReference section */")
    add("")

    # ---- XCSwiftPackageProductDependency ----
    add("/* Begin XCSwiftPackageProductDependency section */")
    add("\t\t{} /* XCSwiftPackageProductDependency \"{}\" */ = {{".format(ids.spm_product, SPM_PRODUCT))
    add("\t\t\tisa = XCSwiftPackageProductDependency;")
    add("\t\t\tpackage = {} /* XCRemoteSwiftPackageReference \"{}\" */;".format(ids.spm_remote, SPM_PRODUCT))
    add("\t\t\tproductName = {};".format(SPM_PRODUCT))
    add("\t\t};")
    add("/* End XCSwiftPackageProductDependency section */")
    add("")

    add("\t};")
    add("\trootObject = {} /* Project object */;".format(ids.project))
    add("}")
    return "\n".join(out) + "\n"


# --------------------------------------------------------------- scheme file --
def render_scheme(ids):
    build_ref = """            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{tid}"
               BuildableName = "{target}.app"
               BlueprintName = "{target}"
               ReferencedContainer = "container:{xcodeproj}">
            </BuildableReference>""".format(tid=ids.target, target=TARGET, xcodeproj=XCODEPROJ)

    return """<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "{last}"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
{build_ref}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
{build_ref}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
{build_ref}
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
""".format(last=LAST_UPGRADE, build_ref=build_ref)


# ------------------------------------------------------------ resource files --
INFO_PLIST = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
\t<key>CFBundleDevelopmentRegion</key>
\t<string>$(DEVELOPMENT_LANGUAGE)</string>
\t<key>CFBundleDisplayName</key>
\t<string>Z30Mate</string>
\t<key>CFBundleExecutable</key>
\t<string>$(EXECUTABLE_NAME)</string>
\t<key>CFBundleIdentifier</key>
\t<string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
\t<key>CFBundleInfoDictionaryVersion</key>
\t<string>6.0</string>
\t<key>CFBundleName</key>
\t<string>$(PRODUCT_NAME)</string>
\t<key>CFBundlePackageType</key>
\t<string>APPL</string>
\t<key>CFBundleShortVersionString</key>
\t<string>$(MARKETING_VERSION)</string>
\t<key>CFBundleVersion</key>
\t<string>$(CURRENT_PROJECT_VERSION)</string>
\t<key>ITSAppUsesNonExemptEncryption</key>
\t<false/>
\t<key>LSRequiresIPhoneOS</key>
\t<true/>
\t<key>NSPhotoLibraryUsageDescription</key>
\t<string>仅用于读取你选择的照片的拍摄参数（快门、光圈、ISO、焦距），照片不会上传或离开你的设备。</string>
\t<key>UILaunchScreen</key>
\t<dict/>
\t<key>UIRequiredDeviceCapabilities</key>
\t<array>
\t\t<string>arm64</string>
\t</array>
\t<key>UISupportedInterfaceOrientations</key>
\t<array>
\t\t<string>UIInterfaceOrientationPortrait</string>
\t\t<string>UIInterfaceOrientationLandscapeLeft</string>
\t\t<string>UIInterfaceOrientationLandscapeRight</string>
\t</array>
\t<key>UISupportedInterfaceOrientations~ipad</key>
\t<array>
\t\t<string>UIInterfaceOrientationPortrait</string>
\t\t<string>UIInterfaceOrientationPortraitUpsideDown</string>
\t\t<string>UIInterfaceOrientationLandscapeLeft</string>
\t\t<string>UIInterfaceOrientationLandscapeRight</string>
\t</array>
</dict>
</plist>
"""

ASSETS_ROOT = {"info": {"author": "xcode", "version": 1}}
APPICON = {
    "images": [
        {
            "filename": "AppIcon-1024x1024.png",
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        }
    ],
    "info": {"author": "xcode", "version": 1},
}


# --------------------------------------------------------------- verification --
def verify(project_dir: Path, src_root: Path, all_swift, app_sources):
    pbx = project_dir / "project.pbxproj"
    text = pbx.read_text(encoding="utf-8")

    # --- 结构校验：ID 唯一、引用有定义、无未加引号的含空格值 ---
    import re
    from collections import Counter
    defs = re.findall(r'^\t\t([0-9A-F]{24})\s*(?:/\*.*?\*/)?\s*=\s*\{', text, re.M)
    dup_ids = [k for k, v in Counter(defs).items() if v > 1]
    all_ids = set(re.findall(r'\b([0-9A-F]{24})\b', text))
    dangling = all_ids - set(defs)
    # OpenStep 里 = 右边含空格但没引号的值是语法错误
    bad_values = []
    for ln in text.splitlines():
        if "=" not in ln or ln.strip().startswith("//"):
            continue
        # 去掉尾随 /* ... */ 注释再判断值本身是否含未加引号的空格
        clean = re.sub(r'/\*.*?\*/', '', ln)
        m = re.match(r'^\s*([A-Za-z_][A-Za-z0-9_ ]*)\s*=\s*([^;]*);\s*$', clean)
        if m and " " in m.group(2).strip() and not m.group(2).strip().startswith(('"', "(", "{")):
            bad_values.append(ln.strip())
    print("[verify] 对象 ID 唯一                 :", "OK" if not dup_ids else dup_ids)
    print("[verify] 悬空引用                     :", "无" if not dangling else sorted(dangling)[:5])
    print("[verify] 未加引号的含空格值           :", "无" if not bad_values else bad_values[:5])

    # 源码文件引用数 = 磁盘 .swift 数
    swift_ref_lines = [
        ln for ln in text.splitlines()
        if "isa = PBXFileReference;" in ln and "lastKnownFileType = sourcecode.swift" in ln
    ]
    src_build_lines = [
        ln for ln in text.splitlines()
        if "isa = PBXBuildFile;" in ln and "fileRef =" in ln and "in Sources" in ln
    ]
    disk_swift = len(all_swift)
    ref_count = len(swift_ref_lines)
    src_count = len(src_build_lines)

    # 逐文件核对引用是否存在
    missing = []
    for rel in all_swift:
        name = rel.split("/")[-1]
        if not any("/* " + name in ln for ln in swift_ref_lines):
            # 同名文件可能重复，退而核对 basename 出现在 pbx 中
            if name not in text:
                missing.append(rel)

    print("[verify] 磁盘 .swift 文件数            :", disk_swift)
    print("[verify] PBXFileReference(swift) 数   :", ref_count)
    print("[verify] Sources phase 的 PBXBuildFile:", src_count)
    print("[verify] 预期 Sources（排除 SPM-only）:", len(app_sources))
    print("[verify] 缺失文件引用                 :", missing if missing else "无")
    ok = (
        disk_swift == 83
        and ref_count == disk_swift
        and src_count == len(app_sources)
        and src_count == 76
        and not missing
        and not dup_ids
        and not dangling
        and not bad_values
    )
    print("[verify] 结论                         :", "PASS" if ok else "FAIL")
    return ok


# ----------------------------------------------------------------------- main --
def main() -> int:
    parser = argparse.ArgumentParser(description="生成/校验 Z30Mate Xcode App 工程")
    parser.add_argument(
        "--root",
        default=str(Path(__file__).resolve().parent.parent),
        help="项目根目录（默认：脚本所在目录的上一级）",
    )
    parser.add_argument("--check", action="store_true", help="只校验，不写文件")
    args = parser.parse_args()

    root = Path(args.root).resolve()
    src_root = root / SRC_FOLDER
    project_dir = root / XCODEPROJ

    if not src_root.is_dir():
        print("ERROR: 找不到源码目录:", src_root, file=sys.stderr)
        return 2

    all_swift, app_sources, others = discover(src_root)

    if args.check:
        return 0 if verify(project_dir, src_root, all_swift, app_sources) else 1

    ids = IDs(app_sources, all_swift, others)

    pbx = render_pbxproj(ids, all_swift, app_sources, others)
    scheme = render_scheme(ids)

    project_dir.mkdir(parents=True, exist_ok=True)
    (project_dir / "project.pbxproj").write_text(pbx, encoding="utf-8")

    scheme_dir = project_dir / "xcshareddata" / "xcschemes"
    scheme_dir.mkdir(parents=True, exist_ok=True)
    (scheme_dir / (TARGET + ".xcscheme")).write_text(scheme, encoding="utf-8")

    # Info.plist / Assets / 单色图标
    (src_root / "Info.plist").write_text(INFO_PLIST, encoding="utf-8")
    assets = src_root / "Assets.xcassets"
    icon = assets / "AppIcon.appiconset"
    icon.mkdir(parents=True, exist_ok=True)
    (assets / "Contents.json").write_text(
        json.dumps(ASSETS_ROOT, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (icon / "Contents.json").write_text(
        json.dumps(APPICON, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    write_solid_png(icon / "AppIcon-1024x1024.png", 1024, 1024, bytes.fromhex("FFB224FF"))

    print("[generate] 工程目录 :", project_dir)
    print("[generate] Swift 总数 :", len(all_swift))
    print("[generate] App 源码   :", len(app_sources))
    print("[generate] SPM-only  :", len(all_swift) - len(app_sources), "（Package.swift + 6 tests）")
    return 0 if verify(project_dir, src_root, all_swift, app_sources) else 1


if __name__ == "__main__":
    sys.exit(main())
