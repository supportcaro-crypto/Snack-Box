import 'package:flutter/services.dart';

String? get appRole => switch (appFlavor) {
  'customer' => 'customer',
  'restaurant' => 'restaurant',
  'driver' => 'driver',
  'admin' => 'admin',
  _ => null,
};
