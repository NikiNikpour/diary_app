abstract interface class CredentialStore {
  Future<String?> read();
  Future<void> write(String verifier);
  Future<void> delete();
}
