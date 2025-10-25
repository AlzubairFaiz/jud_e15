class Court {
  final int? id;
  final String name;

  Court({this.id, required this.name});

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
    };
  }

  static Court fromMap(Map<String, dynamic> map) {
    return Court(
      id: map['id'],
      name: map['name'],
    );
  }
}
