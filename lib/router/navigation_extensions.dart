import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

extension AppNavigation on BuildContext {
  /// Goes back to the page below, or opens [name] when there is none, for
  /// example when this page was opened from a link.
  void popOrGoNamed(
    String name, {
    Map<String, String> pathParameters = const {},
    Map<String, String> queryParameters = const {},
  }) {
    if (canPop()) {
      pop();
      return;
    }
    goNamed(
      name,
      pathParameters: pathParameters,
      queryParameters: queryParameters,
    );
  }
}
