; Debug-info metadata: specialized nodes of every kind that can be in a
; module's metadata block, reachable from named metadata and from the !dbg
; attachments of global variables and functions, but with no debug locations
; on instructions and no debug records (which are unsupported); and a node
; used by only one function, which LLVM writes in its own metadata block.
source_filename = "debug-info.c"
target datalayout = "e-m:e-i8:8:32-i16:16:32-i64:64-i128:128-n32:64-S128-Fn32"
target triple = "aarch64-unknown-linux-gnu"

@counter = global i32 0, align 4, !dbg !0
@point = global [2 x i32] zeroinitializer, align 4, !dbg !30

define i32 @square(i32 %x) !dbg !20 {
entry:
  %r = mul i32 %x, %x, !custom !96
  ret i32 %r
}

define internal void @helper() !dbg !60 {
  ret void
}

declare !dbg !40 void @external(i32)

!llvm.dbg.cu = !{!2, !89}
!llvm.module.flags = !{!50, !51, !52}
!llvm.ident = !{!53}
!debug.extra = !{!70, !71, !72, !73, !74, !75, !76, !77, !78, !79, !80, !81, !82, !83, !84, !85, !86, !87, !88, !89, !90, !91, !92, !93, !94, !95}

!0 = !DIGlobalVariableExpression(var: !1, expr: !DIExpression())
!1 = distinct !DIGlobalVariable(name: "counter", scope: !2, file: !3, line: 1, type: !6, isLocal: false, isDefinition: true, align: 32)
!2 = distinct !DICompileUnit(language: DW_LANG_C11, file: !3, producer: "clang version 23.1.5", isOptimized: true, flags: "-O1 -g", runtimeVersion: 0, splitDebugFilename: "debug-info.dwo", emissionKind: FullDebug, enums: !4, retainedTypes: !9, globals: !10, imports: !11, macros: !12, dwoId: 1234567890123, splitDebugInlining: false, debugInfoForProfiling: true, nameTableKind: GNU, rangesBaseAddress: true, sysroot: "/", sdk: "MacOSX.sdk")
!3 = !DIFile(filename: "debug-info.c", directory: "/src", checksumkind: CSK_MD5, checksum: "0123456789abcdef0123456789abcdef", source: "int counter;\0A")
!4 = !{!5}
!5 = !DICompositeType(tag: DW_TAG_enumeration_type, name: "color", file: !3, line: 3, baseType: !7, size: 32, align: 32, flags: DIFlagEnumClass, elements: !8, identifier: "_ZTS5color", enumKind: DW_APPLE_ENUM_KIND_Open)
!6 = !DIBasicType(name: "int", size: 32, encoding: DW_ATE_signed)
!7 = !DIBasicType(name: "unsigned int", size: 32, encoding: DW_ATE_unsigned, flags: DIFlagBigEndian, num_extra_inhabitants: 1, dataSize: 32)
!8 = !{!13, !14, !15}
!9 = !{!16, !17, !18}
!10 = !{!0, !29}
!11 = !{!19}
!12 = !{!26}
!13 = !DIEnumerator(name: "red", value: 0, isUnsigned: true)
!14 = !DIEnumerator(name: "green", value: -1)
!15 = !DIEnumerator(name: "wide", value: 123456789012345678901234567890)
!16 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !6, size: 64, align: 64, dwarfAddressSpace: 1)
!17 = !DICompositeType(tag: DW_TAG_structure_type, name: "pair", file: !3, line: 5, size: 64, elements: !23, identifier: "_ZTS4pair", templateParams: !24)
!18 = !DIDerivedType(tag: DW_TAG_typedef, name: "pair_t", file: !3, line: 9, baseType: !17, annotations: !25)
!19 = !DIImportedEntity(tag: DW_TAG_imported_module, scope: !2, entity: !27, file: !3, line: 11, name: "renamed", elements: !{})
!20 = distinct !DISubprogram(name: "square", linkageName: "square", scope: !3, file: !3, line: 13, type: !21, scopeLine: 13, flags: DIFlagPrototyped, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2, retainedNodes: !28, thrownTypes: !{}, annotations: !25, targetFuncName: "target", keyInstructions: true)
!21 = !DISubroutineType(cc: DW_CC_normal, types: !22)
!22 = !{!6, !6}
!23 = !{!31, !32}
!24 = !{!33, !34}
!25 = !{!{!"annotation", i32 1}}
!26 = !DIMacroFile(line: 0, file: !3, nodes: !35)
!27 = !DINamespace(name: "ns", scope: null, exportSymbols: true)
!28 = !{!36, !37}
!29 = !DIGlobalVariableExpression(var: !38, expr: !DIExpression(DW_OP_constu, 42, DW_OP_stack_value))
!30 = !DIGlobalVariableExpression(var: !39, expr: !DIExpression(DW_OP_plus_uconst, 4))
!31 = !DIDerivedType(tag: DW_TAG_member, name: "first", scope: !17, file: !3, line: 6, baseType: !6, size: 32, flags: DIFlagPublic)
!32 = !DIDerivedType(tag: DW_TAG_member, name: "second", scope: !17, file: !3, line: 7, baseType: !6, size: 32, offset: 32, flags: DIFlagProtected | DIFlagBitField, extraData: i64 32)
!33 = !DITemplateTypeParameter(name: "T", type: !6, defaulted: true)
!34 = !DITemplateValueParameter(name: "N", type: !6, value: i32 3)
!35 = !{!41, !42}
!36 = !DILocalVariable(name: "x", arg: 1, scope: !20, file: !3, line: 13, type: !6, flags: DIFlagArtificial | DIFlagObjectPointer, align: 32)
!37 = !DILabel(scope: !20, name: "done", file: !3, line: 15, column: 3, isArtificial: true, coroSuspendIdx: 7)
!38 = distinct !DIGlobalVariable(name: "answer", linkageName: "_answer", scope: !27, file: !3, line: 17, type: !43, isLocal: true, isDefinition: true, templateParams: !24, declaration: !44, annotations: !25)
!39 = distinct !DIGlobalVariable(name: "point", scope: !2, file: !3, line: 18, type: !45, isLocal: false, isDefinition: true)
!40 = !DISubprogram(name: "external", scope: !17, file: !3, line: 19, type: !21, flags: DIFlagPrototyped, spFlags: DISPFlagPureVirtual, virtualIndex: 2, thisAdjustment: -8, containingType: !17)
!41 = !DIMacro(type: DW_MACINFO_define, line: 1, name: "ANSWER", value: "42")
!42 = !DIMacro(type: DW_MACINFO_undef, line: 2, name: "OTHER")
!43 = !DIDerivedType(tag: DW_TAG_const_type, baseType: !6)
!44 = !DIDerivedType(tag: DW_TAG_member, name: "answer", scope: !17, file: !3, line: 17, baseType: !6, flags: DIFlagStaticMember)
!45 = !DICompositeType(tag: DW_TAG_array_type, baseType: !6, size: 64, elements: !46)
!46 = !{!47}
!47 = !DISubrange(count: 2, lowerBound: 0)
!50 = !{i32 7, !"Dwarf Version", i32 5}
!51 = !{i32 2, !"Debug Info Version", i32 3}
!52 = !{i32 1, !"wchar_size", i32 4}
!53 = !{!"clang version 23.1.5"}
!60 = distinct !DISubprogram(name: "helper", scope: !27, file: !3, line: 21, type: !61, scopeLine: 22, spFlags: DISPFlagLocalToUnit | DISPFlagDefinition, unit: !2)
!61 = !DISubroutineType(flags: DIFlagNoReturn, types: !{null})
!70 = !DILocation(line: 14, column: 10, scope: !20)
!71 = distinct !DILocation(line: 30, column: 2, scope: !72, inlinedAt: !70, isImplicitCode: true, atomGroup: 5, atomRank: 2)
!72 = distinct !DILexicalBlock(scope: !60, file: !3, line: 22, column: 7)
!73 = !DILexicalBlockFile(scope: !72, file: !3, discriminator: 4)
!74 = !GenericDINode(tag: DW_TAG_entry_point, header: "header", operands: {!6, null, !"op"})
!75 = !DISubrange(count: !76, lowerBound: 1, stride: i64 4)
!76 = !DILocalVariable(name: "n", scope: !20, file: !3, line: 13, type: !6)
!77 = !DIExpression(DW_OP_push_object_address, DW_OP_deref, DW_OP_LLVM_fragment, 0, 32)
!78 = !DIGenericSubrange(count: !77, lowerBound: !77, stride: !77)
!79 = !DIStringType(name: "character(*)", stringLength: !76, stringLengthExpression: !77, stringLocationExpression: !77, size: 32, align: 8, encoding: DW_ATE_UTF)
!80 = !DIFixedPointType(name: "fp_rational", scope: !2, file: !3, line: 2, size: 32, align: 32, encoding: DW_ATE_unsigned_fixed, kind: Rational, numerator: 1234, denominator: 5678)
!81 = !DIFixedPointType(name: "fp_decimal", size: 32, encoding: DW_ATE_signed_fixed, kind: Decimal, factor: -4, flags: DIFlagArtificial)
!82 = !DISubrangeType(name: "small", scope: !2, file: !3, line: 3, size: 8, align: 8, flags: DIFlagArtificial, baseType: !6, lowerBound: i64 -5, upperBound: i64 5, stride: !77, bias: i64 1)
!83 = !DICommonBlock(scope: !20, declaration: !39, name: "block", file: !3, line: 4)
!84 = !DIModule(scope: null, name: "Module", configMacros: "-DX", includePath: "/inc", apinotes: "m.apinotes", file: !3, line: 9, isDecl: true)
!85 = !DIObjCProperty(name: "prop", file: !3, line: 5, setter: "setProp:", getter: "prop", attributes: 7, type: !6)
!86 = !DIBasicType(tag: DW_TAG_unspecified_type, name: "decltype(nullptr)")
!87 = !DICompositeType(tag: DW_TAG_variant_part, name: "variants", scope: !17, file: !3, size: 64, discriminator: !31, num_extra_inhabitants: 3, specification: !17, vtableHolder: !17, runtimeLang: DW_LANG_Rust, flags: DIFlagFwdDecl | DIFlagMultipleInheritance)
!88 = !DIFile(filename: "empty-source.c", directory: "", source: "")
!89 = distinct !DICompileUnit(sourceLanguageName: DW_LNAME_C_plus_plus, sourceLanguageVersion: 201703, file: !88, emissionKind: LineTablesOnly, nameTableKind: None)
!90 = !DIImportedEntity(tag: DW_TAG_imported_declaration, scope: !27, entity: !40)
!91 = !DIDerivedType(tag: DW_TAG_inheritance, scope: !17, baseType: !87, flags: DIFlagVirtual | DIFlagPrivate, extraData: i32 0)
!92 = !DITemplateValueParameter(tag: DW_TAG_GNU_template_template_param, name: "TT", value: !"pair")
!93 = !DIMacroFile(type: DW_MACINFO_start_file, line: 7, file: !88, nodes: !{})
!94 = !DICompositeType(tag: DW_TAG_array_type, baseType: !6, elements: !46, dataLocation: !77, associated: !77, allocated: !77, rank: i64 2, bitStride: i64 16)
!95 = !DIDerivedType(tag: DW_TAG_LLVM_ptrauth_type, baseType: !16, ptrAuthKey: 2, ptrAuthIsAddressDiscriminated: true, ptrAuthExtraDiscriminator: 1234, ptrAuthIsaPointer: true, ptrAuthAuthenticatesNullValues: true)
!96 = !{!97}
!97 = !DIBasicType(name: "only used in @square", size: 8, encoding: DW_ATE_signed_char)
