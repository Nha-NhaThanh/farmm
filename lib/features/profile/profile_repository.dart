import '../../core/api_client.dart';
import 'profile_model.dart';

class ProfileRepository {
  final ApiClient _api = ApiClient.instance;

  Future<Profile> get() async =>
      Profile.fromJson(await _api.get('/profile') as Map<String, dynamic>);

  Future<Profile> update(Map<String, dynamic> body) async =>
      Profile.fromJson(await _api.put('/profile', body) as Map<String, dynamic>);
}
