import 'package:flutter_test/flutter_test.dart';
import 'package:dgt_app/core/constants/api_constants.dart';

void main() {
  group('ApiConstants', () {
    test('defines production and local baseUrl constants', () {
      expect(ApiConstants.productionBaseUrl, 'https://api.digital-teachers.com');
      expect(ApiConstants.localBaseUrl, 'http://172.16.100.48:4002');
    });

    test('uses the LAN server by default', () {
      expect(ApiConstants.baseUrl, ApiConstants.localBaseUrl);
    });

    test('all endpoints are prefixed with /api', () {
      expect(ApiConstants.loginPath, startsWith('/api'));
      expect(ApiConstants.registerPath, startsWith('/api'));
      expect(ApiConstants.currentUserPath, startsWith('/api'));
      expect(ApiConstants.gradesPath, startsWith('/api'));
      expect(ApiConstants.lessonsPath, startsWith('/api'));
    });
  });
}
