#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/command open
      rhobin/macho/visitor open
      rhombus open)

@title(~tag: "macho-command-properties"){Properties of Load Commands}

@docmodule(~open, rhobin/macho/command)

These annotations and classes are for the arguments of the
methods that visit load commands (see
@secref("macho-commands")). See @secref("macho-open-enums")
for the enumerations that also allow numbers.

@//=============================================================================
@section(~tag: "macho-command-build"){Build Information}

@doc(
  class Version(
    major :: Int.in(0, 0xFFFF),
    minor :: Byte = 0,
    patch :: Byte = 0,
  )
){
  A version number, which Mach-O packs into 32 bits.
}

@doc(
  enum Platform
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | macos
  | ios
  | tvos
  | watchos
  | bridgeos
  | maccatalyst
  | iossimulator
  | tvossimulator
  | watchossimulator
  | driverkit
  | visionos
  | visionossimulator
  | firmware
  | sepos
){
  A platform that an object is built for, for
  @rhombus(ObjectVisitor.build_version). Each symbol
  corresponds to the @tt{PLATFORM_} constant of the same
  name, in uppercase.
}

@doc(
  enum Tool
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | clang
  | swift
  | ld
  | lld
  | metal
  | airlld
  | airnt
  | airnt_plugin
  | airpack
  | gpuarchiver
  | metal_framework
){
  The kind of a @rhombus(BuildTool, ~class). Each symbol
  corresponds to the @tt{TOOL_} constant of the same name,
  in uppercase.
}

@doc(
  class BuildTool(
    ~tool: tool :: Tool,
    ~version: version :: Version,
  )
){
  A tool that built an object, and its version, for
  @rhombus(ObjectVisitor.build_version).
}

@doc(
  enum VersionMinPlatform
  | macos
  | ios
  | tvos
  | watchos
){
  A platform that has a load command of its own for the
  minimum OS version, for
  @rhombus(ObjectVisitor.version_min).
}

@//=============================================================================
@section(~tag: "macho-command-types"){Command Types}

@doc(
  enum CommandType
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | segment
  | symtab
  | symseg
  | thread
  | unixthread
  | loadfvmlib
  | idfvmlib
  | ident
  | fvmfile
  | prepage
  | dysymtab
  | load_dylib
  | id_dylib
  | load_dylinker
  | id_dylinker
  | prebound_dylib
  | routines
  | sub_framework
  | sub_umbrella
  | sub_client
  | sub_library
  | twolevel_hints
  | prebind_cksum
  | load_weak_dylib
  | segment_64
  | routines_64
  | uuid
  | rpath
  | code_signature
  | segment_split_info
  | reexport_dylib
  | lazy_load_dylib
  | encryption_info
  | dyld_info
  | dyld_info_only
  | load_upward_dylib
  | version_min_macosx
  | version_min_iphoneos
  | function_starts
  | dyld_environment
  | main
  | data_in_code
  | source_version
  | dylib_code_sign_drs
  | encryption_info_64
  | linker_option
  | linker_optimization_hint
  | version_min_tvos
  | version_min_watchos
  | note
  | build_version
  | dyld_exports_trie
  | dyld_chained_fixups
  | fileset_entry
  | atom_info
){
  A load command's type (@tt{cmd}), for
  @rhombus(ObjectVisitor.link_edit_data) and
  @rhombus(ObjectVisitor.raw_command). Each symbol
  corresponds to the @tt{LC_} constant of the same name, in
  uppercase.
}
