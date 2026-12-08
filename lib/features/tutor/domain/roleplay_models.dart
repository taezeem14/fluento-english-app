import 'dart:convert';

import 'package:equatable/equatable.dart';

/// Pedagogical rating for a learner's chosen roleplay response.
enum RoleplayChoiceQuality {
  ideal,
  acceptable,
  needsFix;

  /// Parses raw JSON quality string (`ideal`, `acceptable`, `needs_fix`).
  static RoleplayChoiceQuality fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'ideal':
        return RoleplayChoiceQuality.ideal;
      case 'needs_fix':
      case 'needsfix':
      case 'suboptimal':
        return RoleplayChoiceQuality.needsFix;
      case 'acceptable':
      default:
        return RoleplayChoiceQuality.acceptable;
    }
  }
}

/// A selectable learner response inside a [RoleplayNode].
final class RoleplayChoice extends Equatable {
  const RoleplayChoice({
    required this.id,
    required this.textEn,
    required this.textUr,
    required this.quality,
    required this.feedbackEn,
    required this.feedbackUr,
    this.nextNodeId,
    this.hasExplicitNext = true,
  });

  /// Parses a choice from JSON supporting both `next_turn_id` and `next_node_id`.
  factory RoleplayChoice.fromJson(Map<String, Object?> json) {
    final hasExplicitNext =
        json.containsKey('next_turn_id') || json.containsKey('next_node_id');
    final rawNext = json.containsKey('next_turn_id')
        ? json['next_turn_id']
        : json['next_node_id'];

    return RoleplayChoice(
      id: (json['id'] as String? ?? '').trim(),
      textEn: (json['text_en'] as String? ?? '').trim(),
      textUr: (json['text_ur'] as String? ?? '').trim(),
      quality: RoleplayChoiceQuality.fromString(json['quality'] as String?),
      feedbackEn: (json['feedback_en'] as String? ?? '').trim(),
      feedbackUr: (json['feedback_ur'] as String? ?? '').trim(),
      nextNodeId: rawNext is String ? rawNext.trim() : null,
      hasExplicitNext: hasExplicitNext,
    );
  }

  /// Unique choice identifier within the node.
  final String id;

  /// English phrase spoken by the learner.
  final String textEn;

  /// Urdu (Nastaliq) translation of the phrase.
  final String textUr;

  /// Pedagogical quality rating (`ideal`, `acceptable`, `needsFix`).
  final RoleplayChoiceQuality quality;

  /// English feedback shown after selecting this choice.
  final String feedbackEn;

  /// Urdu feedback shown after selecting this choice.
  final String feedbackUr;

  /// Target node/turn ID to advance to, or `null` when ending the roleplay.
  final String? nextNodeId;

  /// Whether the JSON explicitly specified a transition target (`null` = end).
  final bool hasExplicitNext;

  /// Convenience flag when choice is polite/correct (`ideal` or `acceptable`).
  bool get isPoliteOrAcceptable => quality != RoleplayChoiceQuality.needsFix;

  @override
  List<Object?> get props => <Object?>[
    id,
    textEn,
    textUr,
    quality,
    feedbackEn,
    feedbackUr,
    nextNodeId,
    hasExplicitNext,
  ];
}

/// A single NPC turn / conversation node in a [RoleplayScenario].
final class RoleplayNode extends Equatable {
  const RoleplayNode({
    required this.id,
    required this.botTextEn,
    required this.botTextUr,
    required this.choices,
    this.hintUr = '',
    this.hintEn = '',
  });

  /// Parses a turn/node JSON object (`turns` or `nodes` schema).
  factory RoleplayNode.fromJson(
    Map<String, Object?> json, {
    String? fallbackId,
  }) {
    final rawChoices = json['choices'];
    final choices = <RoleplayChoice>[];
    if (rawChoices is List<Object?>) {
      for (final item in rawChoices) {
        if (item is Map<Object?, Object?>) {
          choices.add(RoleplayChoice.fromJson(_stringKeyedMap(item)));
        }
      }
    }

    final botTextEn =
        (json['bot_text_en'] as String? ??
                json['npc_text_en'] as String? ??
                json['prompt_en'] as String? ??
                '')
            .trim();
    final botTextUr =
        (json['bot_text_ur'] as String? ??
                json['npc_text_ur'] as String? ??
                json['prompt_ur'] as String? ??
                '')
            .trim();

    return RoleplayNode(
      id: (json['id'] as String? ?? fallbackId ?? '').trim(),
      botTextEn: botTextEn,
      botTextUr: botTextUr,
      hintUr: (json['hint_ur'] as String? ?? '').trim(),
      hintEn: (json['hint_en'] as String? ?? '').trim(),
      choices: List<RoleplayChoice>.unmodifiable(choices),
    );
  }

  /// Turn / node identifier.
  final String id;

  /// NPC line in English.
  final String botTextEn;

  /// NPC line translated into Urdu.
  final String botTextUr;

  /// Optional Urdu coaching hint for this turn.
  final String hintUr;

  /// Optional English coaching hint for this turn.
  final String hintEn;

  /// Branching learner choices available at this turn.
  final List<RoleplayChoice> choices;

  /// Returns `true` when this node has no outgoing learner choices.
  bool get isTerminal => choices.isEmpty;

  @override
  List<Object?> get props => <Object?>[
    id,
    botTextEn,
    botTextUr,
    hintUr,
    hintEn,
    choices,
  ];
}

/// Complete interactive branching roleplay scenario.
final class RoleplayScenario extends Equatable {
  const RoleplayScenario({
    required this.id,
    required this.unitId,
    required this.cefr,
    required this.emoji,
    required this.titles,
    required this.settings,
    required this.botName,
    required this.botRoles,
    required this.startNodeId,
    required this.nodes,
    required this.orderedNodeIds,
  });

  /// Parses a scenario JSON entry from `roleplays.json` (or node-tree format).
  factory RoleplayScenario.fromJson(Map<String, Object?> json) {
    final orderedIds = <String>[];
    final nodesMap = <String, RoleplayNode>{};

    final rawNodes = json['turns'] ?? json['nodes'];
    if (rawNodes is List<Object?>) {
      for (var i = 0; i < rawNodes.length; i++) {
        final item = rawNodes[i];
        if (item is Map<Object?, Object?>) {
          final node = RoleplayNode.fromJson(
            _stringKeyedMap(item),
            fallbackId: 't${i + 1}',
          );
          if (node.id.isNotEmpty) {
            orderedIds.add(node.id);
            nodesMap[node.id] = node;
          }
        }
      }
    } else if (rawNodes is Map<Object?, Object?>) {
      for (final entry in rawNodes.entries) {
        if (entry.value is Map<Object?, Object?>) {
          final id = entry.key.toString().trim();
          final nodeMap = _stringKeyedMap(
            entry.value! as Map<Object?, Object?>,
          );
          final node = RoleplayNode.fromJson(nodeMap, fallbackId: id);
          if (node.id.isNotEmpty) {
            orderedIds.add(node.id);
            nodesMap[node.id] = node;
          }
        }
      }
    }

    final rawStartId =
        (json['start_turn_id'] as String? ??
                json['start_node_id'] as String? ??
                '')
            .trim();
    final startNodeId =
        rawStartId.isNotEmpty && nodesMap.containsKey(rawStartId)
        ? rawStartId
        : (orderedIds.isNotEmpty ? orderedIds.first : '');

    return RoleplayScenario(
      id: (json['id'] as String? ?? '').trim(),
      unitId: (json['unit_id'] as String? ?? '').trim(),
      cefr: (json['cefr'] as String? ?? 'A1').trim(),
      emoji: (json['emoji'] as String? ?? '💬').trim(),
      titles: _parseLocalizedMap(json['title']),
      settings: _parseLocalizedMap(json['setting']),
      botName: (json['bot_name'] as String? ?? 'Bolt').trim(),
      botRoles: _parseLocalizedMap(json['bot_role']),
      startNodeId: startNodeId,
      nodes: Map<String, RoleplayNode>.unmodifiable(nodesMap),
      orderedNodeIds: List<String>.unmodifiable(orderedIds),
    );
  }

  /// Scenario identifier (e.g. `rp_cafe`).
  final String id;

  /// Curriculum unit ID linked to this scenario.
  final String unitId;

  /// CEFR level (`A1`, `A2`, `B1`, `B2`).
  final String cefr;

  /// Representative scenario emoji.
  final String emoji;

  /// Multilingual scenario title map (`en`, `ur`, `hi`, `ar`, `ps`, `bn`).
  final Map<String, String> titles;

  /// Multilingual scenario setting description map.
  final Map<String, String> settings;

  /// NPC display name.
  final String botName;

  /// Multilingual NPC role map.
  final Map<String, String> botRoles;

  /// ID of the opening [RoleplayNode].
  final String startNodeId;

  /// Lookup table of all nodes/turns keyed by ID.
  final Map<String, RoleplayNode> nodes;

  /// Original declaration order of node IDs for linear fallback & progress bar.
  final List<String> orderedNodeIds;

  /// Total number of turns/steps in this scenario.
  int get totalTurns => orderedNodeIds.length;

  /// Starting node of the conversation, or `null` if empty.
  RoleplayNode? get startNode =>
      nodes[startNodeId] ??
      (orderedNodeIds.isNotEmpty ? nodes[orderedNodeIds.first] : null);

  /// Resolves the localized title for [langCode] (fallback `en` -> `ur`).
  String titleFor(String langCode) => _resolveLocalized(titles, langCode);

  /// Resolves the localized setting description for [langCode].
  String settingFor(String langCode) => _resolveLocalized(settings, langCode);

  /// Resolves the localized NPC role for [langCode].
  String botRoleFor(String langCode) => _resolveLocalized(botRoles, langCode);

  /// Looks up a node by [nodeId].
  RoleplayNode? nodeById(String nodeId) => nodes[nodeId];

  /// Returns 1-based step index of [nodeId] for progress display.
  int stepNumberFor(String nodeId) {
    final idx = orderedNodeIds.indexOf(nodeId);
    return idx >= 0 ? idx + 1 : 1;
  }

  /// Resolves the next [RoleplayNode] after [currentNode] and [choice], or
  /// `null` when the roleplay completes.
  RoleplayNode? nextNodeAfter(RoleplayNode currentNode, RoleplayChoice choice) {
    if (choice.hasExplicitNext) {
      final nextId = choice.nextNodeId;
      if (nextId == null || nextId.isEmpty) {
        return null;
      }
      return nodes[nextId];
    }
    final currentIndex = orderedNodeIds.indexOf(currentNode.id);
    if (currentIndex < 0 || currentIndex + 1 >= orderedNodeIds.length) {
      return null;
    }
    return nodes[orderedNodeIds[currentIndex + 1]];
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    unitId,
    cefr,
    emoji,
    titles,
    settings,
    botName,
    botRoles,
    startNodeId,
    nodes,
    orderedNodeIds,
  ];
}

/// Top-level container parsed from `roleplays.json`.
final class RoleplayPack extends Equatable {
  const RoleplayPack({required this.schemaVersion, required this.scenarios});

  /// Decodes a raw JSON string into a [RoleplayPack].
  factory RoleplayPack.fromJsonString(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<Object?, Object?>) {
      throw const FormatException('Roleplay JSON root must be an object.');
    }
    return RoleplayPack.fromJson(_stringKeyedMap(decoded));
  }

  /// Decodes a JSON map into a [RoleplayPack].
  factory RoleplayPack.fromJson(Map<String, Object?> json) {
    final rawList = json['roleplays'] ?? json['scenarios'];
    final scenarios = <RoleplayScenario>[];
    if (rawList is List<Object?>) {
      for (final item in rawList) {
        if (item is Map<Object?, Object?>) {
          scenarios.add(RoleplayScenario.fromJson(_stringKeyedMap(item)));
        }
      }
    }
    return RoleplayPack(
      schemaVersion: (json['schema_version'] as num?)?.toInt() ?? 1,
      scenarios: List<RoleplayScenario>.unmodifiable(scenarios),
    );
  }

  /// Pack schema version.
  final int schemaVersion;

  /// All parsed branching roleplay scenarios.
  final List<RoleplayScenario> scenarios;

  @override
  List<Object?> get props => <Object?>[schemaVersion, scenarios];
}

Map<String, Object?> _stringKeyedMap(Map<Object?, Object?> source) {
  return <String, Object?>{
    for (final entry in source.entries) entry.key.toString(): entry.value,
  };
}

Map<String, String> _parseLocalizedMap(Object? raw) {
  if (raw is String) {
    final trimmed = raw.trim();
    return trimmed.isEmpty
        ? const <String, String>{}
        : <String, String>{'en': trimmed};
  }
  if (raw is! Map<Object?, Object?>) {
    return const <String, String>{};
  }
  final result = <String, String>{};
  for (final entry in raw.entries) {
    final val = entry.value;
    if (val is String && val.trim().isNotEmpty) {
      result[entry.key.toString().trim().toLowerCase()] = val.trim();
    }
  }
  return Map<String, String>.unmodifiable(result);
}

String _resolveLocalized(Map<String, String> map, String langCode) {
  if (map.isEmpty) {
    return '';
  }
  final lower = langCode.trim().toLowerCase();
  final sep = lower.indexOf(RegExp('[-_]'));
  final normalized = sep > 0 ? lower.substring(0, sep) : lower;

  final candidates = <String>[normalized, 'en', 'ur'];
  for (final key in candidates) {
    final value = map[key];
    if (value != null && value.isNotEmpty) {
      return value;
    }
  }
  return map.values.first;
}
