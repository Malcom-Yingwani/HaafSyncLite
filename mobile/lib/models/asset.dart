/// How healthy an asset is. Each value carries the exact string the API uses.
enum Status {
  ok('OK'),
  warning('WARNING'),
  fault('FAULT');

  const Status(this.apiValue);

  /// The string sent to and received from the backend, e.g. "FAULT".
  final String apiValue;

  /// Turn the backend's string into a [Status]. Throws if it is unknown.
  static Status fromApi(String value) =>
      Status.values.firstWhere((s) => s.apiValue == value);
}

/// One machine, exactly as the backend describes it.
class Asset {
  const Asset({
    required this.id,
    required this.name,
    required this.location,
    required this.status,
    required this.note,
    required this.version,
    required this.updatedAt,
    required this.updatedBy,
  });

  final String id;
  final String name;
  final String location;
  final Status status;

  /// Optional free text. Null when there is no note.
  final String? note;

  /// Goes up by one on every change. Used to detect stale writes (409).
  final int version;
  final DateTime updatedAt;

  /// The client_id of whoever made the last change.
  final String updatedBy;

  /// Build an [Asset] from the JSON the backend sends (snake_case keys).
  factory Asset.fromJson(Map<String, dynamic> json) => Asset(
        id: json['id'] as String,
        name: json['name'] as String,
        location: json['location'] as String,
        status: Status.fromApi(json['status'] as String),
        note: json['note'] as String?,
        version: json['version'] as int,
        updatedAt: DateTime.parse(json['updated_at'] as String),
        updatedBy: json['updated_by'] as String,
      );
}

/// One message pushed over the WebSocket: "created", "updated" or "deleted".
class AssetEvent {
  const AssetEvent({required this.type, required this.asset});

  final String type;
  final Asset asset;

  factory AssetEvent.fromJson(Map<String, dynamic> json) => AssetEvent(
        type: json['type'] as String,
        asset: Asset.fromJson(json['asset'] as Map<String, dynamic>),
      );
}
