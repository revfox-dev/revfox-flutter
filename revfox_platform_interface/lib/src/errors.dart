/// Every failure the SDK reports. [code] is stable and safe to branch on —
/// the same codes the native SDKs use, such as `not_initialized`,
/// `purchase_failed` or `package_not_found`. [message] is for people.
class RevFoxException implements Exception {
  const RevFoxException(this.code, this.message, [this.userInfo = const {}]);

  final String code;
  final String message;
  final Map<String, String> userInfo;

  @override
  String toString() => 'RevFoxException($code: $message'
      '${userInfo.isEmpty ? '' : ', $userInfo'})';
}
