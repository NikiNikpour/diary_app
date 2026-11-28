import 'package:diary_app/features/security/domain/credentials.dart';

class TestCredentials implements CredentialStore {
  String? value;

  @override
  Future<void> delete() async {
    value = null;
  }

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String verifier) async {
    value = verifier;
  }
}
