import 'package:flutter/services.dart';

String? get appRole => switch (appFlavor) {
  'customer' => 'customer',
  'restaurant' => 'restaurant',
  'driver' => 'driver',
  'admin' => 'admin',
  _ => null,
};

String get appName => switch (appRole) {
  'restaurant' => 'Wassel للمتاجر',
  'driver' => 'Wassel للتوصيل',
  'admin' => 'Wassel للإدارة',
  _ => 'Wassel',
};
