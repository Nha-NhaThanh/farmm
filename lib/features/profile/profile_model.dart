class Profile {
  final String username;
  final String fullName;
  final String? dateOfBirth; // yyyy-MM-dd
  final int? age;
  final String? gender;
  final String? phone;
  final String? addressLine;
  final String? district;
  final String? province;
  final String? country;

  const Profile({
    required this.username,
    required this.fullName,
    this.dateOfBirth,
    this.age,
    this.gender,
    this.phone,
    this.addressLine,
    this.district,
    this.province,
    this.country,
  });

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        username: (j['username'] ?? '') as String,
        fullName: (j['full_name'] ?? '') as String,
        dateOfBirth: j['date_of_birth'] as String?,
        age: j['age'] == null ? null : int.tryParse(j['age'].toString()),
        gender: j['gender'] as String?,
        phone: j['phone'] as String?,
        addressLine: j['address_line'] as String?,
        district: j['district'] as String?,
        province: j['province'] as String?,
        country: j['country'] as String?,
      );
}
