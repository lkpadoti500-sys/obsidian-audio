class PlaylistModel {
  final String id;
  final String name;
  final String description;
  final List<int> trackIds;
  final int createdAt;
  final int updatedAt;
  final bool isSmart;

  const PlaylistModel({
    required this.id,
    required this.name,
    this.description = '',
    required this.trackIds,
    required this.createdAt,
    required this.updatedAt,
    this.isSmart = false,
  });

  int get trackCount => trackIds.length;

  PlaylistModel copyWith({
    String? name,
    String? description,
    List<int>? trackIds,
    int? updatedAt,
  }) {
    return PlaylistModel(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      trackIds: trackIds ?? this.trackIds,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSmart: isSmart,
    );
  }
}
