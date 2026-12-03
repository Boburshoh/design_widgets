import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final Map<String, Set<String>> imports = _imports();
  final List<String> files = <String>[
    for (final List<String> layer in _layers.values)
      for (final String file in layer) '$file.dart',
  ];
  final Map<String, int> order = <String, int>{
    for (final (int stage, List<String> layer) in _layers.values.indexed)
      for (final String file in layer) '$file.dart': stage,
  };

  test('every source file belongs to exactly one import layer', () {
    expect(files, unorderedEquals(imports.keys));
  });

  test('font readers only import font readers and common utilities', () {
    final Set<String> allowed = <String>{
      for (final String font in _layers['Fonts']!) '$font.dart',
      'awaited_resource.dart',
      'code_point_at.dart',
      'dart_literal.dart',
      'font_name.dart',
      'variable_font_axes.dart',
    };
    for (final String font in <String>[..._layers['Fonts']!, 'font_measures']) {
      expect(allowed, containsAll(imports['$font.dart']!), reason: font);
    }
  });

  test('source files only import their own layer or an earlier layer', () {
    final Set<(String, String)> found = <(String, String)>{};
    for (final MapEntry<String, Set<String>>(key: String file, value: Set<String> dependencies) in imports.entries) {
      for (final String dependency in dependencies) {
        expect(order, contains(dependency), reason: '$file -> $dependency');
        if (order[dependency]! > order[file]!) {
          found.add((file, dependency));
        }
      }
    }
    expect(found, _allowedImports);
  });

  test('frames and text are two branches that never import each other', () {
    Set<String> filesOf(Iterable<String> names) => <String>{for (final String name in names) '$name.dart'};
    final Set<String> frames = filesOf(<String>[..._layers['Frames']!, ..._frameWidgets]);
    final Set<String> text = filesOf(<String>[
      for (final String layer
          in _layers.keys.skipWhile((String l) => l != 'Fonts').takeWhile((String l) => l != 'Frames'))
        ..._layers[layer]!,
      ..._textWidgets,
    ]);
    expect(frames.intersection(text), isEmpty);
    for (final String file in frames) {
      expect(imports[file]!.intersection(text), isEmpty, reason: '$file imports a font or text file');
    }
    for (final String file in text) {
      expect(imports[file]!.intersection(frames), isEmpty, reason: '$file imports a frame file');
    }
  });

  test('no source file imports the package through a barrel', () {
    final RegExp barrel = RegExp(
      r'''^\s*(?:import|export)\s+['"](?:package:design_widgets/(?!src/)|\.\./)''',
      multiLine: true,
    );
    final List<String> found = <String>[
      for (final File file in Directory('lib/src').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && barrel.hasMatch(file.readAsStringSync())) file.uri.pathSegments.last,
    ]..sort();
    expect(found, isEmpty);
  });

  test('only paragraph direction uses Unicode scripts in the text stages', () {
    final RegExp scriptProperty = RegExp(r'\bp\{Script\s*=');
    final List<String> files = <String>[
      for (final File file in Directory('lib/src').listSync(recursive: true).whereType<File>())
        if (file.uri.pathSegments.last.startsWith('text_') &&
            file.uri.pathSegments.last.endsWith('.dart') &&
            file.uri.pathSegments.last != 'text_paragraphs.dart' &&
            scriptProperty.hasMatch(file.readAsStringSync()))
          file.uri.pathSegments.last,
    ]..sort();
    expect(files, isEmpty);
  });

  test('source files have no dependency cycles', () {
    final Set<String> finished = <String>{};
    final List<String> path = <String>[];

    void visit(String file) {
      if (finished.contains(file)) return;
      final int repeated = path.indexOf(file);
      if (repeated >= 0) fail(<String>[...path.skip(repeated), file].join(' -> '));
      path.add(file);
      for (final String dependency in imports[file]!) {
        if (!_allowedImports.contains((file, dependency))) visit(dependency);
      }
      path.removeLast();
      finished.add(file);
    }

    imports.keys.forEach(visit);
  });
}

const Set<(String, String)> _allowedImports = <(String, String)>{};

/// The widgets of the frame branch and of the text branch; the other widgets belong to neither.
const List<String> _frameWidgets = <String>['design_frame', 'frame_child'];
const List<String> _textWidgets = <String>['design_font_scope', 'design_text'];

/// The layers, each importing only itself and those before it. From 'Fonts' up to 'Frames' is the text branch, and
/// 'Frames' the frame branch: the order lists text first, and a test of its own keeps the two apart.
const Map<String, List<String>> _layers = <String, List<String>>{
  'Values and common utilities': <String>[
    'appearance',
    'auto_layout',
    'awaited_resource',
    'code_point_at',
    'corner_radius',
    'dart_literal',
    'effect',
    'effect_plan',
    'effect_reach',
    'effect_texture',
    'ellipse_arc',
    'fill',
    'font_name',
    'hex_color',
    'image_fill',
    'pattern_fill',
    'layout_constraints',
    'layout_sizing',
    'letter_case',
    'noise_coefficients',
    'number_style',
    'open_type_feature',
    'paragraph',
    'render_work_counts',
    'shader_uniforms',
    'stroke',
    'stroke_dashes',
    'stroke_width_profile',
    'styled_text_segment',
    'type_details',
    'typography',
    'variable_font_axes',
  ],
  'Layout engines and child data': <String>['auto_layout_axes', 'box_content', 'frame_parent_data', 'grid_layout'],
  'Painting helpers and geometry': <String>[
    'backdrop_paint_scope',
    'backdrop_painter',
    'background_blur_sampling',
    'blend_drawing',
    'blur_quality',
    'captured_paint',
    'corner_path',
    'design_shaders',
    'draw_commands',
    'effect_drawing',
    'ellipse_geometry',
    'line_cap',
    'line_geometry',
    'line_stroke',
    'image_placement',
    'image_resources',
    'image_sampling',
    'image_thumbnail',
    'kept_step_paintings',
    'layer_wrapper',
    'offscreen_picture',
    'paint_version',
    'paints',
    'pattern_resources',
    'pattern_tiles',
    'pixel_grid',
    'rectangle_corner_path',
    'rectangle_geometry',
    'rectangle_stroke_sides',
    'rectangle_width_band',
    'shape_geometry',
    'sided_outline',
    'stroke_painting',
    'stroke_profile_band',
    'stroke_rendering',
  ],
  'Effects and compositing': <String>[
    'backdrop_effects',
    'backdrop_handoff',
    'content_effects',
    'frame_backdrop',
    'glass_drawing',
    'glass_height_map_drawing',
    'layer_composite',
    'noise_drawing',
    'shadow_painting',
    'texture_drawing',
  ],
  'Shapes': <String>['render_design_rectangle', 'render_design_shape', 'shape_paint_plan'],
  'Fonts': <String>[
    'cff_outlines',
    'character_map',
    'design_fonts',
    'font_arabic_joining',
    'font_bytes',
    'font_canonical_composition',
    'font_fallback_mark_positions',
    'font_fallbacks',
    'font_feature_coverage',
    'font_file',
    'font_indic_data',
    'font_indic_normalization',
    'font_indic_reordering',
    'font_indic_shaping',
    'font_khmer_shaping',
    'font_indic_syllables',
    'font_ligatures',
    'font_mark_composition',
    'font_mark_normalization',
    'font_outlines',
    'font_positioning',
    'font_read_status',
    'font_registry',
    'font_scripts',
    'font_shaping',
    'font_shaping_glyph',
    'font_unicode_marks',
    'glyf_outlines',
    'glyph_outline_source',
    'glyph_variations',
    'item_variation_store',
    'loaded_font',
    'open_type_tables',
    'opentype_layout',
    'outline_sink',
  ],
  'Text values': <String>[
    'text_style',
    'text_resizing',
    'emoji_sequence',
    'text_parts',
    'text_work_counts',
    'text_tolerances',
  ],
  'Text font metrics': <String>['font_measures', 'synthesized_position'],
  'Text runs': <String>['text_run', 'text_underline'],
  'Text run resolution': <String>['text_runs'],
  'Paragraphs': <String>['paragraph_breaks', 'list_markers', 'text_hanging', 'text_paragraphs'],
  'Text pieces': <String>['text_pieces', 'text_paragraph_pool', 'text_glyph_positions'],
  'Line breaking': <String>['text_wrap_rules', 'text_line_breaking', 'text_line_layout', 'text_lines'],
  'Positioned glyphs': <String>['text_advances', 'placed_glyph', 'text_geometry', 'text_glyph_places'],
  'Outlines and decorations': <String>[
    'decoration_shapes',
    'text_decorations',
    'text_emoji',
    'text_outline_pieces',
    'text_stroke_profile',
    'text_letter_paths',
  ],
  'Text glyphs': <String>['text_glyphs'],
  'Typesetting and paint plans': <String>['text_paint_plan', 'text_typeset'],
  'Text rendering': <String>['drawn_text', 'render_design_text'],
  'Frames': <String>['frame_measuring', 'frame_mixing', 'render_design_frame'],
  'Widgets': <String>[
    'design_backdrop',
    'design_blend',
    'design_ellipse',
    'design_font_scope',
    'design_frame',
    'design_line',
    'design_rectangle',
    'design_shape',
    'design_text',
    'design_widgets_loading',
    'frame_child',
    'frame_given_size',
  ],
};

String? _sourceDependency(String target) {
  final Uri uri = Uri.parse(target);
  if (!uri.hasScheme || uri.scheme == 'package' && uri.path.startsWith('design_widgets/src/')) {
    return uri.pathSegments.last;
  }
  return null;
}

Map<String, Set<String>> _imports() {
  final Directory source = Directory('lib/src');
  final List<File> files = source.listSync(recursive: true).whereType<File>().toList()
    ..sort((File a, File b) => a.path.compareTo(b.path));
  // A whole directive, so that each file a conditional import may load is read.
  final RegExp directive = RegExp(r'''^\s*(?:import|export|part)\s+['"][^;]*;''', multiLine: true);
  final RegExp target = RegExp(r'''['"]([^'"]+\.dart)['"]''');
  return <String, Set<String>>{
    for (final File file in files)
      if (file.path.endsWith('.dart'))
        file.uri.pathSegments.last: <String>{
          for (final RegExpMatch match in directive.allMatches(file.readAsStringSync()))
            for (final RegExpMatch uri in target.allMatches(match.group(0)!))
              if (_sourceDependency(uri.group(1)!) case final String dependency) dependency,
        },
  };
}
