class AppUser {
  final String uid;
  final String name;
  final String email;
  final String role;
  final String? grade;
  final String? section;

  AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.role, // 🔥 now required
    this.grade,
    this.section,
  });

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) => AppUser(
    uid: uid,
    name: map['name'] ?? '',
    email: map['email'] ?? '',
    role: map['role'] ?? '', // no default Student
    grade: map['grade'],
    section: map['section'],
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'email': email,
    'role': role,
    'grade': grade,
    'section': section,
  };
}
