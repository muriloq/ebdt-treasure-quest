; Ciclos SG24 em ordem de exibicao. X = destino no backbuffer.
; Cada pose referencia rotinas compiladas de linhas compartilhadas.
desenhar_pose_compilada:
    ldb ,u+
    cmpb #255
    beq criatura_pose_fim
    clra
    cmpb #254
    bne criatura_grupo_pronto
    ldb ,u+
    addd #254
criatura_grupo_pronto:
    lslb
    rola
    ldy #criatura_grupos
    ldy d,y
    jsr ,y
    bra desenhar_pose_compilada
criatura_pose_fim:
    rts
criatura_grupos:
    fdb criatura_grupo_000
    fdb criatura_grupo_001
    fdb criatura_grupo_002
    fdb criatura_grupo_003
    fdb criatura_grupo_004
    fdb criatura_grupo_005
    fdb criatura_grupo_006
    fdb criatura_grupo_007
    fdb criatura_grupo_008
    fdb criatura_grupo_009
    fdb criatura_grupo_010
    fdb criatura_grupo_011
    fdb criatura_grupo_012
    fdb criatura_grupo_013
    fdb criatura_grupo_014
    fdb criatura_grupo_015
    fdb criatura_grupo_016
    fdb criatura_grupo_017
    fdb criatura_grupo_018
    fdb criatura_grupo_019
    fdb criatura_grupo_020
    fdb criatura_grupo_021
    fdb criatura_grupo_022
    fdb criatura_grupo_023
    fdb criatura_grupo_024
    fdb criatura_grupo_025
    fdb criatura_grupo_026
    fdb criatura_grupo_027
    fdb criatura_grupo_028
    fdb criatura_grupo_029
    fdb criatura_grupo_030
    fdb criatura_grupo_031
    fdb criatura_grupo_032
    fdb criatura_grupo_033
    fdb criatura_grupo_034
    fdb criatura_grupo_035
    fdb criatura_grupo_036
    fdb criatura_grupo_037
    fdb criatura_grupo_038
    fdb criatura_grupo_039
    fdb criatura_grupo_040
    fdb criatura_grupo_041
    fdb criatura_grupo_042
    fdb criatura_grupo_043
    fdb criatura_grupo_044
    fdb criatura_grupo_045
    fdb criatura_grupo_046
    fdb criatura_grupo_047
    fdb criatura_grupo_048
    fdb criatura_grupo_049
    fdb criatura_grupo_050
    fdb criatura_grupo_051
    fdb criatura_grupo_052
    fdb criatura_grupo_053
    fdb criatura_grupo_054
    fdb criatura_grupo_055
    fdb criatura_grupo_056
    fdb criatura_grupo_057
    fdb criatura_grupo_058
    fdb criatura_grupo_059
    fdb criatura_grupo_060
    fdb criatura_grupo_061
    fdb criatura_grupo_062
    fdb criatura_grupo_063
    fdb criatura_grupo_064
    fdb criatura_grupo_065
    fdb criatura_grupo_066
    fdb criatura_grupo_067
    fdb criatura_grupo_068
    fdb criatura_grupo_069
    fdb criatura_grupo_070
    fdb criatura_grupo_071
    fdb criatura_grupo_072
    fdb criatura_grupo_073
    fdb criatura_grupo_074
    fdb criatura_grupo_075
    fdb criatura_grupo_076
    fdb criatura_grupo_077
    fdb criatura_grupo_078
    fdb criatura_grupo_079
    fdb criatura_grupo_080
    fdb criatura_grupo_081
    fdb criatura_grupo_082
    fdb criatura_grupo_083
    fdb criatura_grupo_084
    fdb criatura_grupo_085
    fdb criatura_grupo_086
    fdb criatura_grupo_087
    fdb criatura_grupo_088
    fdb criatura_grupo_089
    fdb criatura_grupo_090
    fdb criatura_grupo_091
    fdb criatura_grupo_092
    fdb criatura_grupo_093
    fdb criatura_grupo_094
    fdb criatura_grupo_095
    fdb criatura_grupo_096
    fdb criatura_grupo_097
    fdb criatura_grupo_098
    fdb criatura_grupo_099
    fdb criatura_grupo_100
    fdb criatura_grupo_101
    fdb criatura_grupo_102
    fdb criatura_grupo_103
    fdb criatura_grupo_104
    fdb criatura_grupo_105
    fdb criatura_grupo_106
    fdb criatura_grupo_107
    fdb criatura_grupo_108
    fdb criatura_grupo_109
    fdb criatura_grupo_110
    fdb criatura_grupo_111
    fdb criatura_grupo_112
    fdb criatura_grupo_113
    fdb criatura_grupo_114
    fdb criatura_grupo_115
    fdb criatura_grupo_116
    fdb criatura_grupo_117
    fdb criatura_grupo_118
    fdb criatura_grupo_119
    fdb criatura_grupo_120
    fdb criatura_grupo_121
    fdb criatura_grupo_122
    fdb criatura_grupo_123
    fdb criatura_grupo_124
    fdb criatura_grupo_125
    fdb criatura_grupo_126
    fdb criatura_grupo_127
    fdb criatura_grupo_128
    fdb criatura_grupo_129
    fdb criatura_grupo_130
    fdb criatura_grupo_131
    fdb criatura_grupo_132
    fdb criatura_grupo_133
    fdb criatura_grupo_134
    fdb criatura_grupo_135
    fdb criatura_grupo_136
    fdb criatura_grupo_137
    fdb criatura_grupo_138
    fdb criatura_grupo_139
    fdb criatura_grupo_140
    fdb criatura_grupo_141
    fdb criatura_grupo_142
    fdb criatura_grupo_143
    fdb criatura_grupo_144
    fdb criatura_grupo_145
    fdb criatura_grupo_146
    fdb criatura_grupo_147
    fdb criatura_grupo_148
    fdb criatura_grupo_149
    fdb criatura_grupo_150
    fdb criatura_grupo_151
    fdb criatura_grupo_152
    fdb criatura_grupo_153
    fdb criatura_grupo_154
    fdb criatura_grupo_155
    fdb criatura_grupo_156
    fdb criatura_grupo_157
    fdb criatura_grupo_158
    fdb criatura_grupo_159
    fdb criatura_grupo_160
    fdb criatura_grupo_161
    fdb criatura_grupo_162
    fdb criatura_grupo_163
    fdb criatura_grupo_164
    fdb criatura_grupo_165
    fdb criatura_grupo_166
    fdb criatura_grupo_167
    fdb criatura_grupo_168
    fdb criatura_grupo_169
    fdb criatura_grupo_170
    fdb criatura_grupo_171
    fdb criatura_grupo_172
    fdb criatura_grupo_173
    fdb criatura_grupo_174
    fdb criatura_grupo_175
    fdb criatura_grupo_176
    fdb criatura_grupo_177
    fdb criatura_grupo_178
    fdb criatura_grupo_179
    fdb criatura_grupo_180
    fdb criatura_grupo_181
    fdb criatura_grupo_182
    fdb criatura_grupo_183
    fdb criatura_grupo_184
    fdb criatura_grupo_185
    fdb criatura_grupo_186
    fdb criatura_grupo_187
    fdb criatura_grupo_188
    fdb criatura_grupo_189
    fdb criatura_grupo_190
    fdb criatura_grupo_191
    fdb criatura_grupo_192
    fdb criatura_grupo_193
    fdb criatura_grupo_194
    fdb criatura_grupo_195
    fdb criatura_grupo_196
    fdb criatura_grupo_197
    fdb criatura_grupo_198
    fdb criatura_grupo_199
    fdb criatura_grupo_200
    fdb criatura_grupo_201
    fdb criatura_grupo_202
    fdb criatura_grupo_203
    fdb criatura_grupo_204
    fdb criatura_grupo_205
    fdb criatura_grupo_206
    fdb criatura_grupo_207
    fdb criatura_grupo_208
    fdb criatura_grupo_209
    fdb criatura_grupo_210
    fdb criatura_grupo_211
    fdb criatura_grupo_212
    fdb criatura_grupo_213
    fdb criatura_grupo_214
    fdb criatura_grupo_215
    fdb criatura_grupo_216
    fdb criatura_grupo_217
    fdb criatura_grupo_218
    fdb criatura_grupo_219
    fdb criatura_grupo_220
    fdb criatura_grupo_221
    fdb criatura_grupo_222
    fdb criatura_grupo_223
    fdb criatura_grupo_224
    fdb criatura_grupo_225
    fdb criatura_grupo_226
    fdb criatura_grupo_227
    fdb criatura_grupo_228
    fdb criatura_grupo_229
    fdb criatura_grupo_230
    fdb criatura_grupo_231
    fdb criatura_grupo_232
    fdb criatura_grupo_233
    fdb criatura_grupo_234
    fdb criatura_grupo_235
    fdb criatura_grupo_236
    fdb criatura_grupo_237
    fdb criatura_grupo_238
    fdb criatura_grupo_239
    fdb criatura_grupo_240
    fdb criatura_grupo_241
    fdb criatura_grupo_242
    fdb criatura_grupo_243
    fdb criatura_grupo_244
    fdb criatura_grupo_245
    fdb criatura_grupo_246
    fdb criatura_grupo_247
    fdb criatura_grupo_248
    fdb criatura_grupo_249
    fdb criatura_grupo_250
    fdb criatura_grupo_251
    fdb criatura_grupo_252
    fdb criatura_grupo_253
    fdb criatura_grupo_254
    fdb criatura_grupo_255
    fdb criatura_grupo_256
    fdb criatura_grupo_257
    fdb criatura_grupo_258
    fdb criatura_grupo_259
    fdb criatura_grupo_260
    fdb criatura_grupo_261
    fdb criatura_grupo_262
    fdb criatura_grupo_263
    fdb criatura_grupo_264
    fdb criatura_grupo_265
    fdb criatura_grupo_266
    fdb criatura_grupo_267
    fdb criatura_grupo_268
    fdb criatura_grupo_269
    fdb criatura_grupo_270
    fdb criatura_grupo_271
    fdb criatura_grupo_272
    fdb criatura_grupo_273
    fdb criatura_grupo_274
    fdb criatura_grupo_275
    fdb criatura_grupo_276
    fdb criatura_grupo_277
    fdb criatura_grupo_278
    fdb criatura_grupo_279
    fdb criatura_grupo_280
    fdb criatura_grupo_281
    fdb criatura_grupo_282
    fdb criatura_grupo_283
    fdb criatura_grupo_284
    fdb criatura_grupo_285
    fdb criatura_grupo_286
    fdb criatura_grupo_287
    fdb criatura_grupo_288
    fdb criatura_grupo_289
    fdb criatura_grupo_290
    fdb criatura_grupo_291
    fdb criatura_grupo_292
    fdb criatura_grupo_293
    fdb criatura_grupo_294
    fdb criatura_grupo_295
    fdb criatura_grupo_296
    fdb criatura_grupo_297
ciclos_compilados:
    fdb ciclo_criatura_00
    fcb 3
    fdb 65024
    fdb ciclo_criatura_01
    fcb 4
    fdb 65280
    fdb ciclo_criatura_02
    fcb 4
    fdb 65024
    fdb ciclo_criatura_03
    fcb 4
    fdb 65024
    fdb ciclo_criatura_04
    fcb 32
    fdb 65024
    fdb ciclo_criatura_05
    fcb 32
    fdb 65024
    fdb ciclo_criatura_06
    fcb 4
    fdb 65280
    fdb ciclo_criatura_07
    fcb 96
    fdb 65024
    fdb ciclo_criatura_08
    fcb 32
    fdb 65024
    fdb ciclo_criatura_09
    fcb 2
    fdb 65024
    fdb ciclo_criatura_10
    fcb 32
    fdb 65024
    fdb ciclo_criatura_11
    fcb 2
    fdb 65280
    fdb ciclo_criatura_12
    fcb 4
    fdb 65280
    fdb ciclo_criatura_13
    fcb 1
    fdb 65024
    fdb ciclo_criatura_14
    fcb 4
    fdb 65280
    fdb ciclo_criatura_15
    fcb 2
    fdb 65280
creature_pose_indices:
    fdb criatura_pose_000
    fdb criatura_pose_001
    fdb criatura_pose_002
    fdb criatura_pose_003
    fdb criatura_pose_004
    fdb criatura_pose_005
    fdb criatura_pose_006
    fdb criatura_pose_007
    fdb criatura_pose_008
    fdb criatura_pose_009
    fdb criatura_pose_010
    fdb criatura_pose_011
    fdb criatura_pose_012
    fdb criatura_pose_013
    fdb criatura_pose_014
    fdb criatura_pose_015
    fdb criatura_pose_016
    fdb criatura_pose_017
    fdb criatura_pose_018
    fdb criatura_pose_019
    fdb criatura_pose_020
    fdb criatura_pose_021
    fdb criatura_pose_022
    fdb criatura_pose_023
    fdb criatura_pose_024
    fdb criatura_pose_025
    fdb criatura_pose_026
    fdb criatura_pose_027
    fdb criatura_pose_028
    fdb criatura_pose_029
    fdb criatura_pose_030
    fdb criatura_pose_031
    fdb criatura_pose_032
    fdb criatura_pose_033
    fdb criatura_pose_034
    fdb criatura_pose_035
    fdb criatura_pose_036
    fdb criatura_pose_037
    fdb criatura_pose_038
    fdb criatura_pose_039
    fdb criatura_pose_040
    fdb criatura_pose_041
    fdb criatura_pose_042
    fdb criatura_pose_043
    fdb criatura_pose_044
    fdb criatura_pose_045
    fdb criatura_pose_046
    fdb criatura_pose_047
    fdb criatura_pose_048
    fdb criatura_pose_049
    fdb criatura_pose_050
    fdb criatura_pose_051
    fdb criatura_pose_052
    fdb criatura_pose_053
    fdb criatura_pose_054
    fdb criatura_pose_055
ciclo_criatura_00:
    fcb 0
    fcb 1
    fcb 2
ciclo_criatura_01:
    fcb 3
    fcb 4
    fcb 5
    fcb 6
ciclo_criatura_02:
    fcb 7
    fcb 8
    fcb 9
    fcb 10
ciclo_criatura_03:
    fcb 11
    fcb 12
    fcb 13
    fcb 14
ciclo_criatura_04:
    fcb 15
    fcb 16
    fcb 15
    fcb 16
    fcb 15
    fcb 16
    fcb 15
    fcb 16
    fcb 15
    fcb 16
    fcb 15
    fcb 16
    fcb 15
    fcb 16
    fcb 15
    fcb 16
    fcb 17
    fcb 18
    fcb 17
    fcb 18
    fcb 17
    fcb 18
    fcb 17
    fcb 18
    fcb 17
    fcb 18
    fcb 17
    fcb 18
    fcb 17
    fcb 18
    fcb 17
    fcb 18
ciclo_criatura_05:
    fcb 19
    fcb 20
    fcb 19
    fcb 20
    fcb 19
    fcb 20
    fcb 19
    fcb 20
    fcb 19
    fcb 20
    fcb 19
    fcb 20
    fcb 19
    fcb 20
    fcb 19
    fcb 20
    fcb 21
    fcb 22
    fcb 21
    fcb 22
    fcb 21
    fcb 22
    fcb 21
    fcb 22
    fcb 21
    fcb 22
    fcb 21
    fcb 22
    fcb 21
    fcb 22
    fcb 21
    fcb 22
ciclo_criatura_06:
    fcb 23
    fcb 24
    fcb 25
    fcb 26
ciclo_criatura_07:
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 29
    fcb 27
    fcb 28
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
    fcb 32
    fcb 30
    fcb 31
ciclo_criatura_08:
    fcb 33
    fcb 34
    fcb 33
    fcb 34
    fcb 33
    fcb 34
    fcb 33
    fcb 34
    fcb 33
    fcb 34
    fcb 33
    fcb 34
    fcb 33
    fcb 34
    fcb 33
    fcb 34
    fcb 35
    fcb 36
    fcb 35
    fcb 36
    fcb 35
    fcb 36
    fcb 35
    fcb 36
    fcb 35
    fcb 36
    fcb 35
    fcb 36
    fcb 35
    fcb 36
    fcb 35
    fcb 36
ciclo_criatura_09:
    fcb 37
    fcb 38
ciclo_criatura_10:
    fcb 39
    fcb 40
    fcb 41
    fcb 40
    fcb 41
    fcb 40
    fcb 41
    fcb 40
    fcb 41
    fcb 40
    fcb 41
    fcb 40
    fcb 41
    fcb 40
    fcb 41
    fcb 40
    fcb 41
    fcb 42
    fcb 39
    fcb 42
    fcb 39
    fcb 42
    fcb 39
    fcb 42
    fcb 39
    fcb 42
    fcb 39
    fcb 42
    fcb 39
    fcb 42
    fcb 39
    fcb 42
ciclo_criatura_11:
    fcb 43
    fcb 44
ciclo_criatura_12:
    fcb 45
    fcb 46
    fcb 47
    fcb 48
ciclo_criatura_13:
    fcb 49
ciclo_criatura_14:
    fcb 50
    fcb 51
    fcb 52
    fcb 53
ciclo_criatura_15:
    fcb 54
    fcb 55
criatura_pose_000:
    fcb 0,1,2,3,4,5,6,7,255
criatura_pose_001:
    fcb 0,1,2,3,4,5,8,9,10,255
criatura_pose_002:
    fcb 0,1,2,3,4,5,11,12,13,255
criatura_pose_003:
    fcb 14,15,16,17,18,19,20,21,14,255
criatura_pose_004:
    fcb 14,21,20,19,18,17,16,15,14,255
criatura_pose_005:
    fcb 14,21,20,22,23,24,25,15,14,255
criatura_pose_006:
    fcb 14,15,25,24,23,22,20,21,14,255
criatura_pose_007:
    fcb 26,27,28,29,30,31,32,33,34,27,26,255
criatura_pose_008:
    fcb 26,27,34,33,32,31,30,29,28,27,26,255
criatura_pose_009:
    fcb 26,27,34,33,35,36,37,38,28,27,26,255
criatura_pose_010:
    fcb 26,27,28,38,37,36,35,33,34,27,26,255
criatura_pose_011:
    fcb 39,40,41,39,42,43,44,45,43,39,40,41,39,46,47,48
    fcb 46,49,50,51,49,52,53,54,53,255
criatura_pose_012:
    fcb 55,56,57,55,40,41,39,40,58,59,60,58,61,62,63,61
    fcb 64,65,66,64,67,68,69,67,57,70,53,54,53,255
criatura_pose_013:
    fcb 55,56,57,55,42,41,39,40,41,44,45,43,44,42,49,50
    fcb 51,49,52,53,54,53,255
criatura_pose_014:
    fcb 39,40,41,39,56,57,55,56,71,72,73,71,68,69,67,68
    fcb 40,41,39,40,49,50,51,49,52,53,54,53,255
criatura_pose_015:
    fcb 74,75,76,75,77,78,79,80,79,78,77,81,77,78,82,255
criatura_pose_016:
    fcb 75,76,83,84,82,85,86,87,79,78,77,81,77,78,82,42
    fcb 255
criatura_pose_017:
    fcb 74,88,89,88,79,78,77,81,77,78,79,80,79,78,82,255
criatura_pose_018:
    fcb 88,89,86,90,82,91,83,92,77,78,79,80,79,78,82,42
    fcb 255
criatura_pose_019:
    fcb 93,94,95,96,97,98,99,100,101,100,102,103,104,105,74,255
criatura_pose_020:
    fcb 42,93,106,107,96,97,98,99,100,101,100,102,103,104,105,255
criatura_pose_021:
    fcb 41,108,109,63,110,98,99,111,112,111,113,114,115,116,74,255
criatura_pose_022:
    fcb 42,41,117,118,63,110,98,99,111,112,111,113,114,115,116,255
criatura_pose_023:
    fcb 2,119,120,121,122,123,124,121,120,119,2,255
criatura_pose_024:
    fcb 125,126,127,128,129,130,131,132,131,133,255
criatura_pose_025:
    fcb 134,135,136,137,138,139,140,137,136,135,134,255
criatura_pose_026:
    fcb 133,131,132,131,130,141,142,143,125,255
criatura_pose_027:
    fcb 144,145,146,147,148,144,149,14,150,55,151,152,153,154,155,156
    fcb 255
criatura_pose_028:
    fcb 144,145,146,147,148,144,149,14,150,157,158,54,159,160,255
criatura_pose_029:
    fcb 144,145,146,147,148,144,149,14,150,161,162,133,255
criatura_pose_030:
    fcb 163,164,165,166,167,163,149,14,168,11,159,54,158,13,255
criatura_pose_031:
    fcb 163,164,165,166,167,163,149,14,168,169,162,133,255
criatura_pose_032:
    fcb 163,164,165,166,167,163,149,14,168,39,170,171,172,173,174,175
    fcb 255
criatura_pose_033:
    fcb 74,176,177,178,179,180,181,182,183,184,185,186,42,255
criatura_pose_034:
    fcb 42,79,187,188,189,190,191,192,193,190,189,188,187,79,42,255
criatura_pose_035:
    fcb 74,91,194,195,196,180,197,198,199,200,201,202,42,255
criatura_pose_036:
    fcb 42,203,204,205,206,207,208,77,209,207,206,205,204,203,42,255
criatura_pose_037:
    fcb 210,211,212,213,212,214,215,216,217,218,133,255
criatura_pose_038:
    fcb 210,211,212,213,212,214,215,219,220,221,133,255
criatura_pose_039:
    fcb 42,222,223,224,225,226,227,225,228,255
criatura_pose_040:
    fcb 42,229,230,231,232,233,234,235,226,255
criatura_pose_041:
    fcb 42,236,237,238,232,0,239,232,240,255
criatura_pose_042:
    fcb 42,241,242,243,225,244,245,246,0,255
criatura_pose_043:
    fcb 247,248,249,250,251,252,253,254,0,254,1,254,2,254,3,254
    fcb 4,255
criatura_pose_044:
    fcb 254,4,254,3,254,2,254,1,254,0,253,252,251,250,249,248
    fcb 247,255
criatura_pose_045:
    fcb 254,5,70,254,6,47,254,5,254,7,133,255
criatura_pose_046:
    fcb 133,254,7,254,5,254,8,254,9,254,8,254,5,254,7,133
    fcb 255
criatura_pose_047:
    fcb 133,254,7,254,5,47,254,6,70,254,5,255
criatura_pose_048:
    fcb 133,254,7,254,5,254,10,254,11,254,10,254,5,254,7,133
    fcb 255
criatura_pose_049:
    fcb 254,12,254,13,254,12,254,13,254,12,254,13,254,12,254,13
    fcb 254,12,254,13,254,14,254,15,254,14,254,15,254,14,254,13
    fcb 254,14,254,15,200,254,16,200,254,16,200,254,15,200,254,17
    fcb 254,18,254,16,60,59,60,59,255
criatura_pose_050:
    fcb 254,19,254,20,254,21,254,22,254,23,254,24,254,25,254,26
    fcb 254,19,255
criatura_pose_051:
    fcb 254,19,254,20,254,21,254,27,254,28,254,29,254,30,254,26
    fcb 254,19,255
criatura_pose_052:
    fcb 254,19,254,26,254,25,254,24,254,23,254,27,254,21,254,20
    fcb 254,19,255
criatura_pose_053:
    fcb 254,19,254,26,254,31,254,32,254,33,254,22,254,21,254,20
    fcb 254,19,255
criatura_pose_054:
    fcb 254,34,254,35,254,36,254,37,254,38,254,39,254,40,254,41
    fcb 254,37,79,254,42,254,43,255
criatura_pose_055:
    fcb 254,43,254,42,79,254,37,254,41,254,40,254,39,254,38,254
    fcb 37,254,36,254,35,254,34,255
criatura_grupo_002:
    ldy #1
    bra criatura_linha_000
criatura_grupo_000:
    ldy #4
criatura_linha_000:
    ldd #$C5CF
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_000
    rts
criatura_grupo_001:
    ldy #3
    bra criatura_linha_001
criatura_grupo_234:
    ldy #4
criatura_linha_001:
    ldd #$C5C5
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_001
    rts
criatura_grupo_003:
    ldy #4
criatura_linha_002:
    ldd #$C5CA
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_002
    rts
criatura_grupo_290:
    ldy #1
    bra criatura_linha_003
criatura_grupo_004:
    ldy #4
criatura_linha_003:
    ldd #$8F8A
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_003
    rts
criatura_grupo_085:
    ldy #1
    bra criatura_linha_004
criatura_grupo_089:
    ldy #2
    bra criatura_linha_004
criatura_grupo_005:
    ldy #4
criatura_linha_004:
    lda #$8A
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_004
    rts
criatura_grupo_039:
    ldy #1
    bra criatura_linha_005
criatura_grupo_006:
    ldy #8
    bra criatura_linha_005
criatura_grupo_169:
    ldy #9
criatura_linha_005:
    lda #$BA
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_005
    rts
criatura_grupo_162:
    ldy #2
    bra criatura_linha_006
criatura_grupo_007:
    ldy #4
criatura_linha_006:
    lda #$BF
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_006
    rts
criatura_grupo_170:
    ldy #3
    bra criatura_linha_007
criatura_grupo_008:
    ldy #4
criatura_linha_007:
    ldd #$B5BF
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_007
    rts
criatura_grupo_172:
    ldy #2
    bra criatura_linha_008
criatura_grupo_009:
    ldy #4
criatura_linha_008:
    ldd #$BFB5
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_008
    rts
criatura_grupo_174:
    ldy #2
    bra criatura_linha_009
criatura_grupo_010:
    ldy #4
criatura_linha_009:
    ldd #$BAB5
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_009
    rts
criatura_grupo_066:
    ldy #1
    bra criatura_linha_010
criatura_grupo_154:
    ldy #2
    bra criatura_linha_010
criatura_grupo_011:
    ldy #4
criatura_linha_010:
    ldd #$BAB5
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_010
    rts
criatura_grupo_054:
    ldy #2
    bra criatura_linha_011
criatura_grupo_012:
    ldy #4
criatura_linha_011:
    ldd #$BFBF
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_011
    rts
criatura_grupo_175:
    ldy #1
    bra criatura_linha_012
criatura_grupo_013:
    ldy #4
criatura_linha_012:
    lda #$BA
    sta ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_012
    rts
criatura_grupo_014:
criatura_linha_013:
    lda #$FF
    sta 1,x
    leax 32,x
    rts
criatura_grupo_149:
    ldy #2
    bra criatura_linha_014
criatura_grupo_015:
    ldy #3
    bra criatura_linha_014
criatura_grupo_021:
    ldy #4
criatura_linha_014:
    ldd #$F5FF
    std ,x
    lda #$FA
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_014
    rts
criatura_grupo_016:
criatura_linha_015:
    ldd #$F5FA
    std ,x
    lda #$FA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_017:
    ldy #3
    bra criatura_linha_016
criatura_grupo_023:
    ldy #4
criatura_linha_016:
    ldd #$FFFA
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_016
    rts
criatura_grupo_024:
    ldy #3
    bra criatura_linha_017
criatura_grupo_018:
    ldy #4
criatura_linha_017:
    ldd #$FFF5
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_017
    rts
criatura_grupo_019:
    ldy #4
criatura_linha_018:
    ldd #$FAFF
    std ,x
    lda #$FF
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_018
    rts
criatura_grupo_020:
    ldy #3
criatura_linha_019:
    ldd #$FFFF
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_019
    rts
criatura_grupo_022:
    ldy #4
criatura_linha_020:
    ldd #$FFFF
    std ,x
    lda #$F5
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_020
    rts
criatura_grupo_025:
criatura_linha_021:
    ldd #$F5F5
    std ,x
    lda #$FA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_026:
criatura_linha_022:
    ldd #$B5BA
    std 1,x
    leax 32,x
    rts
criatura_grupo_027:
    ldy #4
criatura_linha_023:
    ldd #$BFBF
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_023
    rts
criatura_grupo_028:
    ldy #3
    bra criatura_linha_024
criatura_grupo_034:
    ldy #4
criatura_linha_024:
    ldd #$B5BF
    std ,x
    ldd #$BFBA
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_024
    rts
criatura_grupo_029:
criatura_linha_025:
    ldd #$B5BF
    std ,x
    ldd #$B5BA
    std 2,x
    leax 32,x
    rts
criatura_grupo_030:
    ldy #3
    bra criatura_linha_026
criatura_grupo_036:
    ldy #4
criatura_linha_026:
    ldd #$BFBF
    std ,x
    ldd #$B5BF
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_026
    rts
criatura_grupo_037:
    ldy #3
    bra criatura_linha_027
criatura_grupo_031:
    ldy #4
criatura_linha_027:
    ldd #$BFBA
    std ,x
    ldd #$BFBF
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_027
    rts
criatura_grupo_032:
    ldy #4
criatura_linha_028:
    ldd #$BFB5
    std ,x
    ldd #$BFBF
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_028
    rts
criatura_grupo_033:
    ldy #3
criatura_linha_029:
    ldd #$BFBF
    std ,x
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_029
    rts
criatura_grupo_035:
    ldy #4
criatura_linha_030:
    ldd #$BFBF
    std ,x
    ldd #$BABF
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_030
    rts
criatura_grupo_038:
criatura_linha_031:
    ldd #$B5BA
    std ,x
    ldd #$BFBA
    std 2,x
    leax 32,x
    rts
criatura_grupo_040:
    ldy #1
    bra criatura_linha_032
criatura_grupo_168:
    ldy #4
criatura_linha_032:
    lda #$FA
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_032
    rts
criatura_grupo_041:
criatura_linha_033:
    lda #$9A
    sta 1,x
    leax 32,x
    rts
criatura_grupo_133:
    ldy #1
    bra criatura_linha_034
criatura_grupo_042:
    ldy #4
    bra criatura_linha_034
criatura_grupo_259:
    ldy #5
    bra criatura_linha_034
criatura_grupo_074:
    ldy #8
criatura_linha_034:
    leax 32,x
    leay -1,y
    bne criatura_linha_034
    rts
criatura_grupo_043:
criatura_linha_035:
    ldd #$9A95
    std ,x
    lda #$95
    sta 2,x
    leax 32,x
    rts
criatura_grupo_044:
criatura_linha_036:
    ldd #$BAB5
    std ,x
    lda #$B5
    sta 2,x
    leax 32,x
    rts
criatura_grupo_045:
criatura_linha_037:
    ldd #$FAF5
    std ,x
    lda #$F5
    sta 2,x
    leax 32,x
    rts
criatura_grupo_046:
criatura_linha_038:
    lda #$FA
    sta ,x
    lda #$F5
    sta 2,x
    leax 32,x
    rts
criatura_grupo_047:
criatura_linha_039:
    lda #$9A
    sta ,x
    lda #$95
    sta 2,x
    leax 32,x
    rts
criatura_grupo_048:
criatura_linha_040:
    lda #$BA
    sta ,x
    lda #$B5
    sta 2,x
    leax 32,x
    rts
criatura_grupo_049:
criatura_linha_041:
    lda #$95
    sta ,x
    lda #$9A
    sta 2,x
    leax 32,x
    rts
criatura_grupo_050:
criatura_linha_042:
    lda #$B5
    sta ,x
    lda #$BA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_051:
criatura_linha_043:
    lda #$F5
    sta ,x
    lda #$FA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_261:
    ldy #2
    bra criatura_linha_044
criatura_grupo_070:
    ldy #3
    bra criatura_linha_044
criatura_grupo_052:
    ldy #4
criatura_linha_044:
    lda #$9F
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_044
    rts
criatura_grupo_053:
criatura_linha_045:
    ldd #$B5BF
    std ,x
    lda #$BA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_055:
    ldy #1
    bra criatura_linha_046
criatura_grupo_161:
    ldy #9
criatura_linha_046:
    lda #$B5
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_046
    rts
criatura_grupo_056:
    ldy #1
    bra criatura_linha_047
criatura_grupo_150:
    ldy #4
criatura_linha_047:
    lda #$F5
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_047
    rts
criatura_grupo_057:
criatura_linha_048:
    lda #$95
    sta 1,x
    leax 32,x
    rts
criatura_grupo_058:
criatura_linha_049:
    lda #$9A
    sta 2,x
    leax 32,x
    rts
criatura_grupo_059:
criatura_linha_050:
    lda #$BA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_060:
criatura_linha_051:
    lda #$FA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_061:
criatura_linha_052:
    lda #$B5
    sta ,x
    leax 32,x
    rts
criatura_grupo_062:
criatura_linha_053:
    lda #$F5
    sta ,x
    leax 32,x
    rts
criatura_grupo_063:
criatura_linha_054:
    lda #$95
    sta ,x
    leax 32,x
    rts
criatura_grupo_064:
criatura_linha_055:
    ldd #$FAF5
    std 1,x
    leax 32,x
    rts
criatura_grupo_065:
criatura_linha_056:
    ldd #$9A95
    std 1,x
    leax 32,x
    rts
criatura_grupo_067:
criatura_linha_057:
    lda #$9A
    sta ,x
    sta 2,x
    leax 32,x
    rts
criatura_grupo_068:
criatura_linha_058:
    lda #$BA
    sta ,x
    sta 2,x
    leax 32,x
    rts
criatura_grupo_069:
criatura_linha_059:
    lda #$FA
    sta ,x
    sta 2,x
    leax 32,x
    rts
criatura_grupo_071:
criatura_linha_060:
    lda #$95
    sta ,x
    sta 2,x
    leax 32,x
    rts
criatura_grupo_072:
criatura_linha_061:
    lda #$B5
    sta ,x
    sta 2,x
    leax 32,x
    rts
criatura_grupo_073:
criatura_linha_062:
    lda #$F5
    sta ,x
    sta 2,x
    leax 32,x
    rts
criatura_grupo_075:
    ldy #1
    bra criatura_linha_063
criatura_grupo_083:
    ldy #2
    bra criatura_linha_063
criatura_grupo_209:
    ldy #4
criatura_linha_063:
    lda #$8F
    sta ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_063
    rts
criatura_grupo_091:
    ldy #1
    bra criatura_linha_064
criatura_grupo_076:
    ldy #2
criatura_linha_064:
    lda #$85
    sta ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_064
    rts
criatura_grupo_077:
    ldy #1
    bra criatura_linha_065
criatura_grupo_084:
    ldy #2
    bra criatura_linha_065
criatura_grupo_194:
    ldy #3
criatura_linha_065:
    ldd #$8F8A
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_065
    rts
criatura_grupo_078:
    ldy #2
criatura_linha_066:
    ldd #$8F8F
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_066
    rts
criatura_grupo_079:
    ldy #1
    bra criatura_linha_067
criatura_grupo_090:
    ldy #2
criatura_linha_067:
    ldd #$858F
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_067
    rts
criatura_grupo_080:
    ldy #4
    bra criatura_linha_068
criatura_grupo_087:
    ldy #5
criatura_linha_068:
    lda #$85
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_068
    rts
criatura_grupo_297:
    ldy #1
    bra criatura_linha_069
criatura_grupo_081:
    ldy #4
    bra criatura_linha_069
criatura_grupo_092:
    ldy #5
criatura_linha_069:
    lda #$8A
    sta ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_069
    rts
criatura_grupo_082:
criatura_linha_070:
    ldd #$858A
    std ,x
    leax 32,x
    rts
criatura_grupo_088:
    ldy #1
    bra criatura_linha_071
criatura_grupo_086:
    ldy #2
criatura_linha_071:
    lda #$8F
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_071
    rts
criatura_grupo_093:
criatura_linha_072:
    lda #$95
    sta 2,x
    leax 32,x
    rts
criatura_grupo_094:
    ldy #2
    bra criatura_linha_073
criatura_grupo_106:
    ldy #3
criatura_linha_073:
    ldd #$9F9A
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_073
    rts
criatura_grupo_095:
criatura_linha_074:
    ldd #$959A
    std 2,x
    leax 32,x
    rts
criatura_grupo_096:
criatura_linha_075:
    lda #$9A
    sta 3,x
    leax 32,x
    rts
criatura_grupo_097:
    ldy #2
criatura_linha_076:
    lda #$9F
    sta ,x
    lda #$9A
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_076
    rts
criatura_grupo_098:
criatura_linha_077:
    lda #$95
    sta ,x
    lda #$9A
    sta 3,x
    leax 32,x
    rts
criatura_grupo_099:
    ldy #3
criatura_linha_078:
    ldd #$959F
    std ,x
    ldd #$9F9A
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_078
    rts
criatura_grupo_100:
criatura_linha_079:
    ldd #$959A
    std ,x
    lda #$9F
    sta 2,x
    leax 32,x
    rts
criatura_grupo_101:
    ldy #1
    bra criatura_linha_080
criatura_grupo_102:
    ldy #2
criatura_linha_080:
    ldd #$959F
    std ,x
    lda #$9F
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_080
    rts
criatura_grupo_103:
criatura_linha_081:
    ldd #$9595
    std ,x
    sta 2,x
    leax 32,x
    rts
criatura_grupo_104:
    ldy #2
criatura_linha_082:
    ldd #$9F95
    std ,x
    lda #$95
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_082
    rts
criatura_grupo_105:
    ldy #5
criatura_linha_083:
    ldd #$9595
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_083
    rts
criatura_grupo_107:
    ldy #4
criatura_linha_084:
    ldd #$9A9A
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_084
    rts
criatura_grupo_108:
    ldy #2
    bra criatura_linha_085
criatura_grupo_117:
    ldy #3
criatura_linha_085:
    ldd #$959F
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_085
    rts
criatura_grupo_109:
criatura_linha_086:
    ldd #$959A
    std ,x
    leax 32,x
    rts
criatura_grupo_110:
    ldy #2
criatura_linha_087:
    lda #$95
    sta ,x
    lda #$9F
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_087
    rts
criatura_grupo_111:
criatura_linha_088:
    ldd #$9F9A
    std 1,x
    lda #$9A
    sta 3,x
    leax 32,x
    rts
criatura_grupo_112:
    ldy #1
    bra criatura_linha_089
criatura_grupo_113:
    ldy #2
criatura_linha_089:
    ldd #$9F9F
    std 1,x
    lda #$9A
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_089
    rts
criatura_grupo_114:
criatura_linha_090:
    ldd #$9A9A
    std 1,x
    sta 3,x
    leax 32,x
    rts
criatura_grupo_115:
    ldy #2
criatura_linha_091:
    ldd #$9A9A
    std 1,x
    lda #$9F
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_091
    rts
criatura_grupo_116:
    ldy #5
criatura_linha_092:
    ldd #$9A9A
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_092
    rts
criatura_grupo_118:
    ldy #4
criatura_linha_093:
    ldd #$9595
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_093
    rts
criatura_grupo_119:
    ldy #3
criatura_linha_094:
    ldd #$CFCF
    std ,x
    lda #$CA
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_094
    rts
criatura_grupo_120:
criatura_linha_095:
    ldd #$CACA
    std ,x
    sta 2,x
    leax 32,x
    rts
criatura_grupo_121:
    ldy #3
criatura_linha_096:
    ldd #$CACA
    std ,x
    lda #$CF
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_096
    rts
criatura_grupo_124:
    ldy #2
    bra criatura_linha_097
criatura_grupo_122:
    ldy #3
    bra criatura_linha_097
criatura_grupo_229:
    ldy #4
criatura_linha_097:
    lda #$CF
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_097
    rts
criatura_grupo_123:
    ldy #3
criatura_linha_098:
    lda #$CA
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_098
    rts
criatura_grupo_125:
    ldy #1
    bra criatura_linha_099
criatura_grupo_241:
    ldy #4
criatura_linha_099:
    lda #$CF
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_099
    rts
criatura_grupo_143:
    ldy #1
    bra criatura_linha_100
criatura_grupo_126:
    ldy #2
criatura_linha_100:
    ldd #$C5CF
    std ,x
    lda #$CA
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_100
    rts
criatura_grupo_127:
    ldy #2
criatura_linha_101:
    ldd #$C5CA
    std ,x
    lda #$CA
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_101
    rts
criatura_grupo_128:
criatura_linha_102:
    ldd #$CFCA
    std ,x
    sta 2,x
    leax 32,x
    rts
criatura_grupo_129:
    ldy #2
    bra criatura_linha_103
criatura_grupo_141:
    ldy #3
criatura_linha_103:
    ldd #$CFCF
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_103
    rts
criatura_grupo_130:
    ldy #5
    bra criatura_linha_104
criatura_grupo_132:
    ldy #6
criatura_linha_104:
    lda #$CA
    sta ,x
    lda #$C5
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_104
    rts
criatura_grupo_131:
    ldy #2
    bra criatura_linha_105
criatura_grupo_236:
    ldy #4
criatura_linha_105:
    lda #$CF
    sta ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_105
    rts
criatura_grupo_134:
criatura_linha_106:
    ldd #$CFCA
    std 1,x
    leax 32,x
    rts
criatura_grupo_135:
    ldy #3
criatura_linha_107:
    ldd #$C5CF
    std ,x
    lda #$CF
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_107
    rts
criatura_grupo_136:
criatura_linha_108:
    ldd #$C5C5
    std ,x
    sta 2,x
    leax 32,x
    rts
criatura_grupo_137:
    ldy #3
criatura_linha_109:
    ldd #$CFC5
    std ,x
    lda #$C5
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_109
    rts
criatura_grupo_140:
    ldy #2
    bra criatura_linha_110
criatura_grupo_138:
    ldy #3
criatura_linha_110:
    lda #$CF
    sta ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_110
    rts
criatura_grupo_139:
    ldy #3
criatura_linha_111:
    lda #$C5
    sta ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_111
    rts
criatura_grupo_142:
    ldy #3
criatura_linha_112:
    ldd #$C5C5
    std ,x
    lda #$CA
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_112
    rts
criatura_grupo_144:
criatura_linha_113:
    ldd #$FFFA
    std 1,x
    leax 32,x
    rts
criatura_grupo_145:
    ; Kanibal: oito pixels escuros no topo, quatro nas duas linhas abaixo.
    ldd #$F0FF
    std 1,x
    ora #$0A
    std 33,x
    std 65,x
    leax 96,x
    rts
criatura_grupo_146:
    ldy #3
criatura_linha_115:
    ldd #$FFFF
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_115
    rts
criatura_grupo_147:
    ldy #4
criatura_linha_116:
    ldd #$F5FF
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_116
    rts
criatura_grupo_148:
criatura_linha_117:
    ldd #$F5FA
    std 1,x
    leax 32,x
    rts
criatura_grupo_151:
    ldy #3
criatura_linha_118:
    ldd #$BFBA
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_118
    rts
criatura_grupo_152:
criatura_linha_119:
    ldd #$BABA
    std 1,x
    leax 32,x
    rts
criatura_grupo_153:
    ldy #2
criatura_linha_120:
    ldd #$BABF
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_120
    rts
criatura_grupo_155:
    ldy #2
criatura_linha_121:
    ldd #$B5BA
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_121
    rts
criatura_grupo_156:
    ldy #1
    bra criatura_linha_122
criatura_grupo_160:
    ldy #4
criatura_linha_122:
    lda #$B5
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_122
    rts
criatura_grupo_173:
    ldy #2
    bra criatura_linha_123
criatura_grupo_157:
    ldy #4
criatura_linha_123:
    ldd #$BAB5
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_123
    rts
criatura_grupo_158:
criatura_linha_124:
    ldd #$BFBF
    std ,x
    lda #$BA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_159:
criatura_linha_125:
    ldd #$B5BF
    std ,x
    lda #$BF
    sta 2,x
    leax 32,x
    rts
criatura_grupo_163:
criatura_linha_126:
    ldd #$F5FF
    std ,x
    leax 32,x
    rts
criatura_grupo_164:
    ; Mesmo recorte, espelhado para o outro lado.
    ldd #$FFF0
    std ,x
    orb #$05
    std 32,x
    std 64,x
    leax 96,x
    rts
criatura_grupo_165:
    ldy #3
criatura_linha_128:
    ldd #$FFFF
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_128
    rts
criatura_grupo_166:
    ldy #4
criatura_linha_129:
    ldd #$FFFA
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_129
    rts
criatura_grupo_167:
criatura_linha_130:
    ldd #$F5FA
    std ,x
    leax 32,x
    rts
criatura_grupo_171:
criatura_linha_131:
    ldd #$B5B5
    std ,x
    leax 32,x
    rts
criatura_grupo_176:
criatura_linha_132:
    lda #$8A
    sta 3,x
    leax 32,x
    rts
criatura_grupo_192:
    ldy #1
    bra criatura_linha_133
criatura_grupo_177:
    ldy #3
criatura_linha_133:
    ldd #$858F
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_133
    rts
criatura_grupo_178:
criatura_linha_134:
    ldd #$858F
    std ,x
    ldd #$8F85
    std 2,x
    leax 32,x
    rts
criatura_grupo_179:
    ldy #2
criatura_linha_135:
    ldd #$8F8F
    std ,x
    ldd #$8F85
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_135
    rts
criatura_grupo_180:
criatura_linha_136:
    ldd #$8F8F
    std ,x
    std 2,x
    leax 32,x
    rts
criatura_grupo_181:
    ldy #4
criatura_linha_137:
    ldd #$8A8A
    std ,x
    ldd #$8A8F
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_137
    rts
criatura_grupo_182:
    ldy #3
criatura_linha_138:
    ldd #$8585
    std ,x
    ldd #$858F
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_138
    rts
criatura_grupo_183:
criatura_linha_139:
    ldd #$8585
    std ,x
    ldd #$858A
    std 2,x
    leax 32,x
    rts
criatura_grupo_184:
criatura_linha_140:
    ldd #$858F
    std ,x
    lda #$8F
    sta 2,x
    leax 32,x
    rts
criatura_grupo_185:
    ldy #2
criatura_linha_141:
    ldd #$8F8F
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_141
    rts
criatura_grupo_186:
    ldy #1
    bra criatura_linha_142
criatura_grupo_291:
    ldy #3
criatura_linha_142:
    ldd #$858F
    std ,x
    lda #$8A
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_142
    rts
criatura_grupo_187:
    ldy #3
criatura_linha_143:
    ldd #$8F8F
    std ,x
    lda #$8A
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_143
    rts
criatura_grupo_188:
criatura_linha_144:
    ldd #$8A8A
    std ,x
    ldd #$8F8A
    std 2,x
    leax 32,x
    rts
criatura_grupo_189:
    ldy #2
criatura_linha_145:
    ldd #$8A8A
    std ,x
    ldd #$8F8F
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_145
    rts
criatura_grupo_190:
criatura_linha_146:
    ldd #$8A8A
    std ,x
    ldd #$858F
    std 2,x
    leax 32,x
    rts
criatura_grupo_191:
    ldy #3
criatura_linha_147:
    ldd #$8585
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_147
    rts
criatura_grupo_193:
    ldy #4
criatura_linha_148:
    lda #$8F
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_148
    rts
criatura_grupo_195:
criatura_linha_149:
    ldd #$8A8F
    std ,x
    ldd #$8F8A
    std 2,x
    leax 32,x
    rts
criatura_grupo_196:
    ldy #2
criatura_linha_150:
    ldd #$8A8F
    std ,x
    ldd #$8F8F
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_150
    rts
criatura_grupo_197:
    ldy #4
criatura_linha_151:
    ldd #$8F85
    std ,x
    ldd #$8585
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_151
    rts
criatura_grupo_198:
    ldy #3
criatura_linha_152:
    ldd #$8F8A
    std ,x
    ldd #$8A8A
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_152
    rts
criatura_grupo_199:
criatura_linha_153:
    ldd #$858A
    std ,x
    ldd #$8A8A
    std 2,x
    leax 32,x
    rts
criatura_grupo_200:
criatura_linha_154:
    ldd #$8F8F
    std 1,x
    lda #$8A
    sta 3,x
    leax 32,x
    rts
criatura_grupo_201:
    ldy #2
criatura_linha_155:
    ldd #$8F8F
    std 1,x
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_155
    rts
criatura_grupo_202:
criatura_linha_156:
    ldd #$858F
    std 1,x
    lda #$8A
    sta 3,x
    leax 32,x
    rts
criatura_grupo_203:
criatura_linha_157:
    ldd #$8F8A
    std 2,x
    leax 32,x
    rts
criatura_grupo_204:
    ldy #3
criatura_linha_158:
    ldd #$858F
    std 1,x
    lda #$8F
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_158
    rts
criatura_grupo_205:
criatura_linha_159:
    ldd #$858F
    std ,x
    ldd #$8585
    std 2,x
    leax 32,x
    rts
criatura_grupo_206:
    ldy #2
criatura_linha_160:
    ldd #$8F8F
    std ,x
    ldd #$8585
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_160
    rts
criatura_grupo_207:
criatura_linha_161:
    ldd #$8F8A
    std ,x
    ldd #$8585
    std 2,x
    leax 32,x
    rts
criatura_grupo_208:
    ldy #3
criatura_linha_162:
    ldd #$8A8A
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_162
    rts
criatura_grupo_210:
criatura_linha_163:
    lda #$EA
    sta 1,x
    leax 32,x
    rts
criatura_grupo_214:
    ldy #1
    bra criatura_linha_164
criatura_grupo_211:
    ldy #4
criatura_linha_164:
    ldd #$E5EF
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_164
    rts
criatura_grupo_212:
    ldy #3
criatura_linha_165:
    ldd #$EFEF
    std ,x
    lda #$EA
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_165
    rts
criatura_grupo_213:
    ; Invasor: recortes largos no topo, estreitos abaixo.
    ldd #$80EA
    std ,x
    sta 2,x
    leax 32,x
    ldy #3
criatura_linha_166:
    ldd #$EAEA
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_166
    rts
criatura_grupo_215:
    ldy #9
criatura_linha_167:
    ldd #$E5E5
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_167
    rts
criatura_grupo_284:
    ldy #1
    bra criatura_linha_168
criatura_grupo_216:
    ldy #2
criatura_linha_168:
    ldd #$E5E5
    std ,x
    lda #$EA
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_168
    rts
criatura_grupo_217:
    ldy #2
criatura_linha_169:
    lda #$E5
    sta ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_169
    rts
criatura_grupo_218:
    ldy #2
criatura_linha_170:
    lda #$EF
    sta ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_170
    rts
criatura_grupo_219:
    ldy #2
criatura_linha_171:
    ldd #$EFE5
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_171
    rts
criatura_grupo_220:
    ldy #2
criatura_linha_172:
    lda #$E5
    sta 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_172
    rts
criatura_grupo_221:
    ldy #2
criatura_linha_173:
    ldd #$E5EA
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_173
    rts
criatura_grupo_222:
    ldy #4
criatura_linha_174:
    lda #$CF
    sta 1,x
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_174
    rts
criatura_grupo_223:
criatura_linha_175:
    ldd #$C5CF
    std ,x
    lda #$CA
    sta 3,x
    leax 32,x
    rts
criatura_grupo_224:
    ldy #3
criatura_linha_176:
    ldd #$C5C5
    std ,x
    lda #$CA
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_176
    rts
criatura_grupo_225:
    ldy #4
criatura_linha_177:
    ldd #$CFCF
    std ,x
    ldd #$CACA
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_177
    rts
criatura_grupo_226:
    ldy #4
criatura_linha_178:
    ldd #$CFCA
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_178
    rts
criatura_grupo_227:
    ldy #4
criatura_linha_179:
    ldd #$CACA
    std ,x
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_179
    rts
criatura_grupo_242:
    ldy #1
    bra criatura_linha_180
criatura_grupo_228:
    ldy #4
criatura_linha_180:
    ldd #$C5CF
    std ,x
    lda #$CF
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_180
    rts
criatura_grupo_230:
    ldy #1
    bra criatura_linha_181
criatura_grupo_240:
    ldy #4
criatura_linha_181:
    lda #$CF
    sta ,x
    ldd #$CFCA
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_181
    rts
criatura_grupo_231:
    ldy #3
criatura_linha_182:
    lda #$CF
    sta ,x
    ldd #$CACA
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_182
    rts
criatura_grupo_232:
    ldy #4
criatura_linha_183:
    ldd #$C5C5
    std ,x
    ldd #$CFCF
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_183
    rts
criatura_grupo_233:
    ldy #4
criatura_linha_184:
    ldd #$C5CF
    std ,x
    ldd #$C5C5
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_184
    rts
criatura_grupo_235:
    ldy #4
criatura_linha_185:
    ldd #$CFC5
    std ,x
    ldd #$CFCF
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_185
    rts
criatura_grupo_237:
criatura_linha_186:
    lda #$C5
    sta ,x
    ldd #$CFCA
    std 2,x
    leax 32,x
    rts
criatura_grupo_238:
    ldy #3
criatura_linha_187:
    lda #$C5
    sta ,x
    ldd #$CACA
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_187
    rts
criatura_grupo_239:
    ldy #4
criatura_linha_188:
    ldd #$C5C5
    std ,x
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_188
    rts
criatura_grupo_243:
    ldy #3
criatura_linha_189:
    ldd #$C5C5
    std ,x
    lda #$CF
    sta 3,x
    leax 32,x
    leay -1,y
    bne criatura_linha_189
    rts
criatura_grupo_244:
    ldy #4
criatura_linha_190:
    ldd #$CACA
    std ,x
    ldd #$CFCA
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_190
    rts
criatura_grupo_245:
    ldy #4
criatura_linha_191:
    ldd #$CACA
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_191
    rts
criatura_grupo_246:
    ldy #4
criatura_linha_192:
    ldd #$CFCF
    std ,x
    ldd #$CACF
    std 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_192
    rts
criatura_grupo_247:
criatura_linha_193:
    lda #$A5
    sta 1,x
    leax 32,x
    rts
criatura_grupo_248:
    ldy #2
criatura_linha_194:
    ldd #$AFAA
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_194
    rts
criatura_grupo_249:
criatura_linha_195:
    ldd #$A5AA
    std 1,x
    leax 32,x
    rts
criatura_grupo_250:
criatura_linha_196:
    lda #$AA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_251:
    ldy #3
criatura_linha_197:
    lda #$AF
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_197
    rts
criatura_grupo_252:
    ldy #4
criatura_linha_198:
    ldd #$AAA5
    std ,x
    lda #$A5
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_198
    rts
criatura_grupo_253:
    ldy #4
criatura_linha_199:
    ldd #$AAAA
    std ,x
    lda #$A5
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_199
    rts
criatura_grupo_254:
    ldy #3
criatura_linha_200:
    lda #$AF
    sta ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_200
    rts
criatura_grupo_255:
criatura_linha_201:
    lda #$A5
    sta ,x
    leax 32,x
    rts
criatura_grupo_256:
criatura_linha_202:
    ldd #$A5AA
    std ,x
    leax 32,x
    rts
criatura_grupo_257:
    ldy #2
criatura_linha_203:
    ldd #$A5AF
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_203
    rts
criatura_grupo_258:
criatura_linha_204:
    lda #$AA
    sta 1,x
    leax 32,x
    rts
criatura_grupo_260:
    ldy #7
criatura_linha_205:
    ldd #$9AFF
    std ,x
    lda #$95
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_205
    rts
criatura_grupo_262:
criatura_linha_206:
    ldd #$FA95
    std 1,x
    leax 32,x
    rts
criatura_grupo_263:
    ldy #6
criatura_linha_207:
    ldd #$95FF
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_207
    rts
criatura_grupo_264:
criatura_linha_208:
    ldd #$9AF5
    std ,x
    leax 32,x
    rts
criatura_grupo_265:
    ldy #6
criatura_linha_209:
    ldd #$9AFF
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_209
    rts
criatura_grupo_266:
criatura_linha_210:
    lda #$8A
    sta 2,x
    leax 32,x
    rts
criatura_grupo_267:
criatura_linha_211:
    lda #$DA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_268:
criatura_linha_212:
    ldd #$858F
    std 1,x
    leax 32,x
    rts
criatura_grupo_269:
criatura_linha_213:
    ldd #$D5DF
    std 1,x
    leax 32,x
    rts
criatura_grupo_270:
criatura_linha_214:
    ldd #$DFDF
    std 1,x
    lda #$DA
    sta 3,x
    leax 32,x
    rts
criatura_grupo_271:
criatura_linha_215:
    ldd #$D5DF
    std ,x
    ldd #$DFDF
    std 2,x
    leax 32,x
    rts
criatura_grupo_272:
criatura_linha_216:
    ldd #$858F
    std ,x
    ldd #$8F8F
    std 2,x
    leax 32,x
    rts
criatura_grupo_273:
criatura_linha_217:
    lda #$EF
    sta 1,x
    leax 32,x
    rts
criatura_grupo_280:
    ldy #3
    bra criatura_linha_218
criatura_grupo_274:
    ldy #4
criatura_linha_218:
    ldd #$E5EF
    std ,x
    lda #$EA
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_218
    rts
criatura_grupo_275:
    ldy #3
    bra criatura_linha_219
criatura_grupo_277:
    ldy #4
criatura_linha_219:
    ldd #$EFEF
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_219
    rts
criatura_grupo_276:
    ldy #4
criatura_linha_220:
    ldd #$EAEA
    std ,x
    lda #$EF
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_220
    rts
criatura_grupo_278:
    ldy #3
criatura_linha_221:
    lda #$EF
    sta ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_221
    rts
criatura_grupo_279:
criatura_linha_222:
    lda #$E5
    sta ,x
    lda #$EA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_281:
    ldy #4
criatura_linha_223:
    ldd #$EFE5
    std ,x
    lda #$E5
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_223
    rts
criatura_grupo_282:
    ldy #4
criatura_linha_224:
    ldd #$EFEF
    std ,x
    lda #$E5
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_224
    rts
criatura_grupo_283:
    ldy #3
criatura_linha_225:
    ldd #$EFE5
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_225
    rts
criatura_grupo_285:
criatura_linha_226:
    ldd #$E5EA
    std ,x
    lda #$EA
    sta 2,x
    leax 32,x
    rts
criatura_grupo_286:
    ldy #3
criatura_linha_227:
    ldd #$EFEA
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_227
    rts
criatura_grupo_287:
    ldy #4
criatura_linha_228:
    ldd #$EAEF
    std ,x
    lda #$EF
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_228
    rts
criatura_grupo_288:
criatura_linha_229:
    lda #$85
    sta 2,x
    leax 32,x
    rts
criatura_grupo_289:
    ldy #3
criatura_linha_230:
    ldd #$8F85
    std 1,x
    leax 32,x
    leay -1,y
    bne criatura_linha_230
    rts
criatura_grupo_292:
criatura_linha_231:
    ldd #$85D5
    std ,x
    lda #$8A
    sta 2,x
    leax 32,x
    rts
criatura_grupo_293:
    ldy #3
criatura_linha_232:
    ldd #$8FD5
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_232
    rts
criatura_grupo_294:
    ldy #3
criatura_linha_233:
    ldd #$8FDA
    std ,x
    sta 2,x
    leax 32,x
    leay -1,y
    bne criatura_linha_233
    rts
criatura_grupo_295:
criatura_linha_234:
    ldd #$85DA
    std ,x
    lda #$8A
    sta 2,x
    leax 32,x
    rts
criatura_grupo_296:
    ldy #3
criatura_linha_235:
    ldd #$8A8F
    std ,x
    leax 32,x
    leay -1,y
    bne criatura_linha_235
    rts
