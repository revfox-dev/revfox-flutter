import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revfox_flutter/revfox_flutter.dart';
import 'package:revfox_flutter/src/version.dart';

const _methods = MethodChannel('revfox_flutter_test');
const _events = EventChannel('revfox_flutter_test/customer_updates');

Map<String, Object?> _customer(
        {String id = 'c1', List<String> benefits = const ['pro']}) =>
    {
      'id': id,
      'isAnonymous': false,
      'benefits': benefits,
      'purchases': [
        {
          'id': 'p1',
          'productId': 'pro_monthly',
          'store': 'APP_STORE',
          'environment': 'SANDBOX',
          'benefits': ['pro'],
          'isActive': true,
          'willRenew': true,
          'inGracePeriod': false,
          'ownership': 'FAMILY_SHARED',
          'purchasedAt': 1700000000000,
          'renewedAt': null,
          'expiresAt': 1702592000000,
          'unsubscribedAt': null,
          'billingIssueDetectedAt': null,
        },
      ],
    };

final _product = {
  'id': 'pro:monthly',
  'kind': 'AUTO_RENEWABLE_SUBSCRIPTION',
  'title': 'Pro',
  'description': 'Everything',
  'price': '9.99',
  'displayPrice': r'$9.99',
  'currencyCode': 'USD',
  'currencySymbol': r'$',
  'subscriptionPeriod': {'unit': 'MONTH', 'value': 1},
  'subscriptionGroupId': 'pro',
  'isFamilyShareable': false,
  'introductoryOffer': {
    'id': 'trial',
    'kind': 'INTRODUCTORY',
    'paymentMode': 'FREE_TRIAL',
    'price': '0',
    'displayPrice': 'Free',
    'period': {'unit': 'WEEK', 'value': 1},
    'periodCount': 1,
  },
  'promotionalOffers': <Object?>[],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late RevFox revfox;
  late List<MethodCall> calls;
  late Object? Function(MethodCall) answer;

  setUp(() {
    calls = [];
    answer = (_) => null;
    messenger.setMockMethodCallHandler(_methods, (call) async {
      calls.add(call);
      return answer(call);
    });
    revfox = RevFox.withChannels(_methods, _events);
  });

  tearDown(() => messenger.setMockMethodCallHandler(_methods, null));

  test('initialize sends the configuration in wire form', () async {
    await revfox.initialize(const RevFoxConfiguration(
      apiKey: 'key',
      baseUrl: 'https://revfox.example.com',
      transactionFinisher: RevFoxTransactionFinisher.manual,
      environment: RevFoxEnvironment.sandbox,
      consumableProductIds: {'coins'},
    ));

    expect(calls.single.method, 'initialize');
    expect(calls.single.arguments, {
      'apiKey': 'key',
      'baseUrl': 'https://revfox.example.com',
      'customerId': null,
      'transactionFinisher': 'MANUAL',
      'allowInsecure': false,
      'environment': 'SANDBOX',
      'consumableProductIds': ['coins'],
      'sdkVersion': revfoxFlutterVersion,
    });
  });

  test('the reported version is the one pubspec.yaml publishes', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(pubspec)!.group(1);
    expect(revfoxFlutterVersion, version);
  });

  test('native errors surface as RevFoxException', () async {
    answer = (_) => throw PlatformException(
          code: 'package_not_found',
          message: 'No package "x".',
          details: {'packageId': 'x'},
        );

    await expectLater(
      revfox.fetchPackage('x'),
      throwsA(isA<RevFoxException>()
          .having((e) => e.code, 'code', 'package_not_found')
          .having((e) => e.message, 'message', 'No package "x".')
          .having((e) => e.userInfo, 'userInfo', {'packageId': 'x'})),
    );
  });

  test('decodes customers', () async {
    answer = (_) => _customer();

    final customer = await revfox.setCustomer('c1');

    expect(calls.single.arguments, {'id': 'c1'});
    expect(customer.id, 'c1');
    expect(customer.benefits, ['pro']);
    final purchase = customer.purchases.single;
    expect(purchase.environment, RevFoxEnvironment.sandbox);
    expect(purchase.ownership, RevFoxOwnershipKind.familyShared);
    expect(purchase.purchasedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000000000));
    expect(purchase.renewedAt, isNull);
  });

  test('decodes products and their offers', () async {
    answer = (_) => [_product];

    final product = (await revfox.fetchProducts(['pro'])).single;

    expect(product.kind, RevFoxProductKind.autoRenewableSubscription);
    expect(product.price, 9.99);
    expect(product.subscriptionPeriod!.unit, RevFoxPeriodUnit.month);
    expect(product.introductoryOffer!.paymentMode,
        RevFoxOfferPaymentMode.freeTrial);
    expect(product.introductoryOffer!.period.unit, RevFoxPeriodUnit.week);
  });

  test('purchase sends the product id and decodes each outcome', () async {
    answer = (_) => [_product];
    final product = (await revfox.fetchProducts(['pro'])).single;

    answer = (_) => {'status': 'userCancelled'};
    expect(await revfox.purchase(product, offer: product.introductoryOffer),
        isA<RevFoxPurchaseCancelled>());
    expect(calls.last.arguments, {
      'productId': 'pro:monthly',
      'packageId': null,
      'offerId': 'trial',
      'promoOffer': null,
      'appAccountToken': null,
      'obfuscatedAccountId': null,
    });

    answer = (_) => {'status': 'pending'};
    expect(await revfox.purchase(product), isA<RevFoxPurchasePending>());

    answer = (_) => {
          'status': 'success',
          'customer': _customer(),
          'transaction': {
            'id': 't1',
            'originalTransactionId': 't1',
            'customerId': 'c1',
            'ownerId': 'c1',
            'environment': 'SANDBOX',
            'store': 'PLAY_STORE',
            'productId': 'pro:monthly',
            'purchasedAt': 1700000000000,
            'type': 'PURCHASE',
            'price': 9,
            'benefits': ['pro'],
            'purchaseToken': 'token',
          },
        };
    final result = await revfox.purchase(product);
    expect(result, isA<RevFoxPurchaseSuccess>());
    final success = result as RevFoxPurchaseSuccess;
    expect(success.transaction.price, 9.0);
    expect(success.transaction.purchaseToken, 'token');
    expect(success.transaction.jws, isNull);
    expect(success.customer.benefits, ['pro']);
  });

  test('a product from a package is bought with that package', () async {
    answer = (_) => {
          'id': 'premium',
          'displayName': 'Premium',
          'products': [
            {..._product, 'packageId': 'premium'},
          ],
          'metadata': <String, Object?>{},
        };
    final product = (await revfox.fetchPackage('premium')).products.single;
    expect(product.packageId, 'premium');

    answer = (_) => {'status': 'userCancelled'};
    await revfox.purchase(product);
    expect((calls.last.arguments as Map)['packageId'], 'premium');
  });

  test('attribute setters name the field they set', () async {
    await revfox.setEmail('ada@example.com');
    await revfox.setTrackingAuthorizationStatus(
      RevFoxTrackingAuthorizationStatus.notDetermined,
    );
    await revfox.setAttributes({'plan': 'team', 'seat': null});

    expect(calls.map((c) => [c.method, c.arguments]), [
      [
        'setAttribute',
        {'field': 'email', 'value': 'ada@example.com'}
      ],
      [
        'setAttribute',
        {'field': 'trackingAuthorizationStatus', 'value': 'notDetermined'}
      ],
      [
        'setAttributes',
        {
          'attributes': {'plan': 'team', 'seat': null}
        }
      ],
    ]);
  });

  group('customerUpdates', () {
    late StreamController<Object?> native;

    setUp(() {
      native = StreamController<Object?>();
      messenger.setMockStreamHandler(
        _events,
        MockStreamHandler.inline(
            onListen: (_, sink) => native.stream.listen(sink.success)),
      );
    });

    tearDown(() => messenger.setMockStreamHandler(_events, null));

    test('catches a later listener up with the current customer', () async {
      answer = (call) =>
          call.method == 'currentCustomer' ? _customer(id: 'now') : null;

      final first = <String>[];
      final second = <String>[];
      final a = revfox.customerUpdates.listen((c) => first.add(c.id));
      await pumpEventQueue();
      final b = revfox.customerUpdates.listen((c) => second.add(c.id));
      await pumpEventQueue();

      native.add(_customer(id: 'next'));
      await pumpEventQueue();

      expect(first, ['now', 'next']);
      expect(second, ['now', 'next']);
      await a.cancel();
      await b.cancel();
    });
  });
}
