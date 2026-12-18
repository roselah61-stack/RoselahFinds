import '../core/network/api_client.dart';
import '../core/storage/token_storage.dart';
import '../models/json.dart';
import '../models/shopping.dart';

class AuthService {
  AuthService(this._api, this._tokens);
  final ApiClient _api;
  final TokenStorage _tokens;

  Future<AppUser> login(String email, String password) async {
    final res = await _api.post('/login', data: {'email': email.trim(), 'password': password, 'device_name': 'mobile'});
    return _store(res);
  }

  Future<AppUser> register({required String name, required String email, String? phone, required String password}) async {
    final res = await _api.post('/register', data: {
      'name': name.trim(),
      'email': email.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      'password': password,
      'password_confirmation': password,
      'device_name': 'mobile',
    });
    return _store(res);
  }

  Future<AppUser?> restore() async {
    if (await _tokens.read() == null) return null;
    final res = await _api.get('/me');
    return AppUser.fromJson((res['data'] as Map).cast());
  }

  Future<void> logout({String? fcmToken}) async {
    try {
      await _api.post('/logout', data: {'fcm_token': ?fcmToken});
    } finally {
      await _tokens.clear();
    }
  }

  Future<String> forgotPassword(String email) async => (await _api.post('/forgot-password', data: {'email': email.trim()}))['message'];

  Future<String> resetPassword({required String email, required String code, required String password}) async =>
      (await _api.post('/reset-password', data: {'email': email.trim(), 'code': code.trim(), 'password': password, 'password_confirmation': password}))['message'];

  Future<AppUser> _store(dynamic res) async {
    final data = (res['data'] as Map).cast<String, dynamic>();
    await _tokens.write(data['token']);
    return AppUser.fromJson((data['user'] as Map).cast());
  }
}

class ProfileService {
  ProfileService(this._api);
  final ApiClient _api;

  Future<(AppUser, Json)> profile() async {
    final d = ((await _api.get('/profile'))['data'] as Map).cast<String, dynamic>();
    return (AppUser.fromJson(d), (d['stats'] as Map).cast<String, dynamic>());
  }

  Future<AppUser> update({String? name, String? email, String? phone}) async {
    final res = await _api.patch('/profile', data: {'name': ?name, 'email': ?email, 'phone': ?phone});
    return AppUser.fromJson((res['data'] as Map).cast());
  }

  Future<void> changePassword(String current, String next) =>
      _api.post('/profile/password', data: {'current_password': current, 'password': next, 'password_confirmation': next});

  Future<void> deleteAccount(String password) => _api.delete('/profile', data: {'password': password});

  Future<List<Address>> addresses() async => listOf((await _api.get('/addresses'))['data'], Address.fromJson);

  Future<Address> saveAddress(Json data, {int? id}) async {
    final res = id == null ? await _api.post('/addresses', data: data) : await _api.patch('/addresses/$id', data: data);
    return Address.fromJson((res['data'] as Map).cast());
  }

  Future<void> deleteAddress(int id) => _api.delete('/addresses/$id');
}
