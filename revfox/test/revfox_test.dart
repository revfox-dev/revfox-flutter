import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:revfox/revfox.dart';
import 'package:revfox_platform_interface/revfox_platform_interface.dart';

/// Records what the static API asks the platform for.
class FakePlatform extends RevFoxPlatform with MockPlatformInterfaceMixin {
  final calls = <List<Object?>>[];
  final updates = StreamController<RevFoxCustomer>.broadcast();

  static const sample = RevFoxCustomer(
      id: 'c1', isAnonymous: false, benefits: ['pro'], purchases: []);

  @override
  Future<void> configure(RevFoxConfiguration configuration) async =>
      calls.add(['configure', configuration.apiKey]);

  @override
  Future<RevFoxCustomer> logIn(String customerId) async {
    calls.add(['logIn', customerId]);
    return sample;
  }

  @override
  Future<void> logOut() async => calls.add(['logOut']);

  @override
  Future<void> setAttribute(String field, String? value) async =>
      calls.add(['setAttribute', field, value]);

  @override
  Future<void> setAttributes(Map<String, String?> attributes) async =>
      calls.add(['setAttributes', attributes]);

  @override
  Future<void> collectDeviceIdentifiers() async =>
      calls.add(['collectDeviceIdentifiers']);

  @override
  Stream<RevFoxCustomer> customerUpdates() => updates.stream;
}

void main() {
  late FakePlatform platform;

  setUp(() {
    platform = FakePlatform();
    RevFoxPlatform.instance = platform;
  });

  test('the static API forwards to the platform', () async {
    await RevFox.configure(const RevFoxConfiguration(
        apiKey: 'key', baseUrl: 'https://revfox.example.com'));
    final customer = await RevFox.logIn('user_1');
    await RevFox.logOut();
    await RevFox.collectDeviceIdentifiers();

    expect(customer.benefits, ['pro']);
    expect(platform.calls, [
      ['configure', 'key'],
      ['logIn', 'user_1'],
      ['logOut'],
      ['collectDeviceIdentifiers'],
    ]);
  });

  test('attribute setters name the field they set', () async {
    await RevFox.setEmail('ada@example.com');
    await RevFox.setAdjustID('adjust-1');
    await RevFox.setFBAnonymousID('fb-1');
    await RevFox.setTrackingAuthorizationStatus(
        RevFoxTrackingAuthorizationStatus.notDetermined);
    await RevFox.setAttributes({'plan': 'team', 'seat': null});

    expect(platform.calls, [
      ['setAttribute', 'email', 'ada@example.com'],
      ['setAttribute', 'adjustID', 'adjust-1'],
      ['setAttribute', 'fbAnonymousID', 'fb-1'],
      ['setAttribute', 'trackingAuthorizationStatus', 'notDetermined'],
      [
        'setAttributes',
        {'plan': 'team', 'seat': null}
      ],
    ]);
  });

  test('customer update listeners are called until removed', () async {
    final seen = <String>[];
    void listener(RevFoxCustomer customer) => seen.add(customer.id);

    RevFox.addCustomerUpdateListener(listener);
    platform.updates.add(FakePlatform.sample);
    await pumpEventQueue();
    RevFox.removeCustomerUpdateListener(listener);
    platform.updates.add(FakePlatform.sample);
    await pumpEventQueue();

    expect(seen, ['c1']);
  });

  test('the reported version is the one this package publishes', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(r'^version:\s*(\S+)', multiLine: true)
        .firstMatch(pubspec)!
        .group(1);
    expect(revfoxFlutterVersion, version);
  });
}
