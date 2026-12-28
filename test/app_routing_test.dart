import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/router/app_router.dart';

void main() {
  test('main is the initial route for the offline personal trial', () {
    expect(AppRouter.main, '/');
  });
}
