import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/user_profile.dart';
import '../repositories/profile_repository.dart';

/// 가입 정보 상태. 7장 ChangeNotifier 방식 (private 상태 + getter + notifyListeners)
class ProfileViewModel extends ChangeNotifier {
  final ProfileRepository _repository;

  ProfileViewModel({required ProfileRepository repository}) : _repository = repository;

  UserProfile? _profile;
  bool _isLoading = false;
  bool _isLoaded = false;
  bool _loadFailed = false;
  String? _errorMessage;
  bool _disposed = false;

  UserProfile? get profile => _profile;
  bool get isLoading => _isLoading;

  /// load()가 한 번 끝났는가 (LocaleProvider.isLoaded와 같은 역할)
  bool get isLoaded => _isLoaded;

  /// 마지막 load()가 실패했는가. 저장 실패와 구분해서 시작 화면 분기에 쓴다.
  bool get loadFailed => _loadFailed;
  String? get errorMessage => _errorMessage;

  Future<void> load(String locale) async {
    if (_isLoading || _disposed) return;
    _isLoading = true;
    _loadFailed = false;
    _errorMessage = null;
    notifyListeners();

    try {
      _profile = await _repository.load();
    } catch (_) {
      _loadFailed = true;
      _errorMessage = AppStrings(locale).profileLoadFailed;
    } finally {
      _isLoading = false;
      _isLoaded = true;
      if (!_disposed) notifyListeners();
    }
  }

  /// 저장에 성공하면 true. 화면은 true일 때 pop한다.
  Future<bool> save(UserProfile profile, String locale) async {
    if (_isLoading || _disposed) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    var saved = false;
    try {
      await _repository.save(profile);
      _profile = profile;
      saved = true;
    } catch (_) {
      _errorMessage = AppStrings(locale).profileSaveFailed;
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
    return saved;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
