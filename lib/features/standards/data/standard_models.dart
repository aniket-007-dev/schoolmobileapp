import 'package:equatable/equatable.dart';

class StandardSubjectOption extends Equatable {
  const StandardSubjectOption({
    required this.id,
    required this.name,
    this.code = '',
    this.isActive = true,
  });

  factory StandardSubjectOption.fromJson(Map<String, Object?> json) {
    return StandardSubjectOption(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      isActive: json['isActive'] != false,
    );
  }

  final String id;
  final String name;
  final String code;
  final bool isActive;

  @override
  List<Object?> get props => [id, name, code, isActive];
}

class StandardsSummary extends Equatable {
  const StandardsSummary({
    this.total = 0,
    this.subjectsCovered = 0,
    this.custom = 0,
    this.subjects = const [],
  });

  factory StandardsSummary.fromJson(Map<String, Object?> json) {
    final rawSubjects = json['subjects'];
    final subjects = <StandardSubjectOption>[
      if (rawSubjects is List)
        for (final entry in rawSubjects)
          if (entry is Map<String, Object?>) StandardSubjectOption.fromJson(entry),
    ];
    return StandardsSummary(
      total: _asInt(json['total']),
      subjectsCovered: _asInt(json['subjectsCovered']),
      custom: _asInt(json['custom']),
      subjects: subjects,
    );
  }

  final int total;
  final int subjectsCovered;
  final int custom;
  final List<StandardSubjectOption> subjects;

  @override
  List<Object?> get props => [total, subjectsCovered, custom, subjects];
}

class StandardDomainGroup extends Equatable {
  const StandardDomainGroup({
    required this.subjectId,
    required this.domainKey,
    required this.domain,
    this.count = 0,
  });

  factory StandardDomainGroup.fromJson(Map<String, Object?> json) {
    return StandardDomainGroup(
      subjectId: (json['subjectId'] ?? '').toString(),
      domainKey: (json['domainKey'] ?? '').toString(),
      domain: (json['domain'] ?? '').toString(),
      count: _asInt(json['count']),
    );
  }

  final String subjectId;
  final String domainKey;
  final String domain;
  final int count;

  @override
  List<Object?> get props => [subjectId, domainKey, domain, count];
}

class CompetencyStandardItem extends Equatable {
  const CompetencyStandardItem({
    required this.id,
    required this.subjectId,
    required this.domain,
    required this.domainKey,
    required this.code,
    required this.title,
    required this.description,
    this.framework = '',
    this.isActive = true,
    this.revision = 0,
  });

  factory CompetencyStandardItem.fromJson(Map<String, Object?> json) {
    return CompetencyStandardItem(
      id: (json['id'] ?? '').toString(),
      subjectId: (json['subjectId'] ?? '').toString(),
      domain: (json['domain'] ?? '').toString(),
      domainKey: (json['domainKey'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      framework: (json['framework'] ?? '').toString(),
      isActive: json['isActive'] != false,
      revision: _asInt(json['revision']),
    );
  }

  final String id;
  final String subjectId;
  final String domain;
  final String domainKey;
  final String code;
  final String title;
  final String description;
  final String framework;
  final bool isActive;
  final int revision;

  @override
  List<Object?> get props => [
        id,
        subjectId,
        domain,
        domainKey,
        code,
        title,
        description,
        framework,
        isActive,
        revision,
      ];
}

int _asInt(Object? value) => value is num ? value.toInt() : int.tryParse('${value ?? ''}') ?? 0;
