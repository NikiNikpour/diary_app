import 'package:shared_preferences/shared_preferences.dart';

class DiaryPreferences {
  DiaryPreferences(this.preferences);
  final SharedPreferences preferences;

  bool get onboarded => preferences.getBool('onboarding_completed') ?? false;

  Future<void> completeOnboarding() async {
    if (!await preferences.setBool('onboarding_completed', true)) {
      throw StateError('Could not persist onboarding');
    }
  }
}
