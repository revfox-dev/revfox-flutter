import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revfox_platform_interface/revfox_platform_interface.dart';
import 'package:revfox_platform_interface/src/codec.dart';

const _methods = MethodChannel('revfox_test');
const _events = EventChannel('revfox_test/customer_updates');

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
          'gracePeriodExpiresAt': 1702600000000,
          'periodType': 'TRIAL',
          'managementUrl': 'https://apps.apple.com/account/subscriptions',
          'pendingProductId': 'pro_monthly',
        },
      ],
    };

final _trial = {
  'id': 'trial',
  'kind': 'INTRODUCTORY',
  'paymentMode': 'FREE_TRIAL',
  'price': '0',
  'displayPrice': 'Free',
  'period': {'unit': 'WEEK', 'value': 1},
  'periodCount': 1,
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
  'introductoryOffer': _trial,
  'promotionalOffers': <Object?>[],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late MethodChannelRevFox revfox;
  late List<MethodCall> calls;
  late Object? Function(MethodCall) answer;

  setUp(() {
    calls = [];
    answer = (_) => null;
    messenger.setMockMethodCallHandler(_methods, (call) async {
      calls.add(call);
      return answer(call);
    });
    revfox = MethodChannelRevFox.withChannels(_methods, _events);
  });

  tearDown(() => messenger.setMockMethodCallHandler(_methods, null));

  test('configure sends the configuration in wire form', () async {
    await revfox.configure(const RevFoxConfiguration(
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
      'showStoreMessagesAutomatically': true,
      'sdkVersion': revfoxFlutterVersion,
    });
  });

  test('the reported version is the one pubspec.yaml publishes', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(r'^version:\s*(\S+)', multiLine: true)
        .firstMatch(pubspec)!
        .group(1);
    expect(revfoxFlutterVersion, version);
  });

  test('native errors surface as RevFoxException', () async {
    answer = (_) => throw PlatformException(
          code: 'package_not_found',
          message: 'No package "x".',
          details: {'packageId': 'x'},
        );

    await expectLater(
      revfox.getPackage('x'),
      throwsA(isA<RevFoxException>()
          .having((e) => e.code, 'code', 'package_not_found')
          .having((e) => e.message, 'message', 'No package "x".')
          .having((e) => e.userInfo, 'userInfo', {'packageId': 'x'})),
    );
  });

  test('decodes customers', () async {
    answer = (_) => _customer();

    final customer = await revfox.logIn('c1');

    expect(calls.single.arguments, {'id': 'c1'});
    expect(customer.id, 'c1');
    expect(customer.benefits, ['pro']);
    final purchase = customer.purchases.single;
    expect(purchase.environment, RevFoxEnvironment.sandbox);
    expect(purchase.ownership, RevFoxOwnershipKind.familyShared);
    expect(purchase.purchasedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000000000));
    expect(purchase.renewedAt, isNull);
    expect(purchase.periodType, RevFoxPeriodType.trial);
    expect(purchase.managementUrl,
        Uri.parse('https://apps.apple.com/account/subscriptions'));
    expect(purchase.gracePeriodExpiresAt,
        DateTime.fromMillisecondsSinceEpoch(1702600000000));
    expect(purchase.pendingProductId, 'pro_monthly');
  });

  test('reads an older native SDK, or a new period type, as full price',
      () async {
    final customer = _customer();
    final purchase = (customer['purchases'] as List).single as Map;
    purchase
      ..remove('gracePeriodExpiresAt')
      ..remove('managementUrl')
      ..remove('pendingProductId')
      ..['periodType'] = 'SOMETHING_NEW';
    answer = (_) => customer;

    final decoded = (await revfox.logIn('c1')).purchases.single;
    expect(decoded.periodType, RevFoxPeriodType.normal);
    expect(decoded.managementUrl, isNull);
    expect(decoded.gracePeriodExpiresAt, isNull);
    expect(decoded.pendingProductId, isNull);
  });

  test('decodes products and their offers', () async {
    answer = (_) => [_product];

    final product = (await revfox.getProducts(['pro'])).single;

    expect(product.kind, RevFoxProductKind.autoRenewableSubscription);
    expect(product.price, 9.99);
    expect(product.subscriptionPeriod!.unit, RevFoxPeriodUnit.month);
    expect(product.introductoryOffer!.paymentMode,
        RevFoxOfferPaymentMode.freeTrial);
    expect(product.introductoryOffer!.period.unit, RevFoxPeriodUnit.week);
  });

  test('purchase sends the product id and decodes each outcome', () async {
    answer = (_) => [_product];
    final product = (await revfox.getProducts(['pro'])).single;

    answer = (_) => {'status': 'userCancelled'};
    expect(await revfox.purchase(product, offer: product.introductoryOffer),
        isA<RevFoxPurchaseCancelled>());
    expect(calls.last.arguments, {
      'productId': 'pro:monthly',
      'packageId': null,
      'offerId': 'trial',
      'offerKind': 'INTRODUCTORY',
      'promoOffer': null,
      'appAccountToken': null,
      'obfuscatedAccountId': null,
      'isPersonalizedPrice': false,
      'replacing': null,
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

  test('an offer without phases on the wire is its own single phase', () async {
    answer = (_) => [_product];

    final offer = (await revfox.getProducts(['pro'])).single.introductoryOffer!;

    expect(offer.tags, isEmpty);
    expect(offer.phases.single.paymentMode, RevFoxOfferPaymentMode.freeTrial);
    expect(offer.phases.single.periodCount, 1);
  });

  test('decodes every offer phase, tags and win-back offers', () async {
    final stepped = {
      'id': 'stepped',
      'kind': 'INTRODUCTORY',
      'paymentMode': 'FREE_TRIAL',
      'price': '0',
      'displayPrice': 'Free',
      'period': {'unit': 'WEEK', 'value': 1},
      'periodCount': 1,
      'tags': ['winback'],
      'phases': [
        {
          'paymentMode': 'FREE_TRIAL',
          'price': '0',
          'displayPrice': 'Free',
          'period': {'unit': 'WEEK', 'value': 1},
          'periodCount': 1,
        },
        {
          'paymentMode': 'PAY_AS_YOU_GO',
          'price': '4.99',
          'displayPrice': r'$4.99',
          'period': {'unit': 'MONTH', 'value': 1},
          'periodCount': 3,
        },
      ],
    };
    final winBack = {..._trial, 'id': 'comeback', 'kind': 'WIN_BACK'};
    answer = (_) => [
          {
            ..._product,
            'introductoryOffer': stepped,
            'winBackOffers': [winBack],
          },
        ];

    final product = (await revfox.getProducts(['pro'])).single;

    final offer = product.introductoryOffer!;
    expect(offer.tags, ['winback']);
    expect(offer.phases.map((p) => p.price), [0, 4.99]);
    expect(offer.phases.last.periodCount, 3);
    expect(product.isEligibleForIntroOffer, isTrue);
    expect(product.winBackOffers.single.kind, RevFoxOfferKind.winBack);

    answer = (_) => {'status': 'userCancelled'};
    await revfox.purchase(product, offer: product.winBackOffers.single);
    expect((calls.last.arguments as Map)['offerKind'], 'WIN_BACK');
  });

  test('purchase sends a replacement and the personalised-price flag',
      () async {
    answer = (_) => [_product];
    final product = (await revfox.getProducts(['pro'])).single;

    answer = (_) => {'status': 'userCancelled'};
    await revfox.purchase(
      product,
      isPersonalizedPrice: true,
      replacing: const RevFoxSubscriptionReplacement(
        oldProductId: 'basic:monthly',
        mode: RevFoxReplacementMode.withTimeProration,
      ),
    );

    final args = calls.last.arguments as Map;
    expect(args['isPersonalizedPrice'], isTrue);
    expect(args['replacing'],
        {'oldProductId': 'basic:monthly', 'mode': 'WITH_TIME_PRORATION'});
  });

  test('store UI calls send their arguments and decode their answers',
      () async {
    answer = (call) => switch (call.method) {
          'setCustomer' => _customer(),
          'fetchProducts' => [_product],
          'beginRefundRequest' => 'USER_CANCELLED',
          'appTransaction' => {
              'originalAppVersion': '1.0',
              'originalPurchaseDate': 1700000000000,
              'appVersion': '2.3',
              'environment': 'SANDBOX',
            },
          'eligibleWinBackOffers' => [
              {..._trial, 'kind': 'WIN_BACK'},
            ],
          _ => null,
        };
    final purchase = (await revfox.logIn('c1')).purchases.single;
    final product = (await revfox.getProducts(['pro'])).single;
    calls.clear();

    await revfox.showStoreMessages({RevFoxStoreMessageType.billingIssue});
    await revfox.showStoreMessages(null);
    await revfox.showManageSubscriptions(subscriptionGroupId: 'pro');
    await revfox.presentOfferCodeRedeemSheet();
    expect(await revfox.beginRefundRequest(purchase),
        RevFoxRefundRequestStatus.userCancelled);
    final appTransaction = await revfox.appTransaction();
    expect(appTransaction.originalAppVersion, '1.0');
    expect(appTransaction.environment, RevFoxEnvironment.sandbox);
    expect((await revfox.eligibleWinBackOffers(product)).single.kind,
        RevFoxOfferKind.winBack);

    expect(calls.map((c) => [c.method, c.arguments]), [
      [
        'showStoreMessages',
        {
          'types': ['BILLING_ISSUE']
        }
      ],
      [
        'showStoreMessages',
        {'types': null}
      ],
      [
        'showManageSubscriptions',
        {'subscriptionGroupId': 'pro'}
      ],
      ['presentOfferCodeRedeemSheet', null],
      [
        'beginRefundRequest',
        {'purchaseId': 'p1'}
      ],
      ['appTransaction', null],
      [
        'eligibleWinBackOffers',
        {'productId': 'pro:monthly'}
      ],
    ]);
  });

  test('purchase intents arrive decoded', () async {
    const intents = EventChannel('revfox_test/purchase_intents');
    revfox = MethodChannelRevFox.withChannels(_methods, _events, intents);
    messenger.setMockStreamHandler(
      intents,
      MockStreamHandler.inline(
        onListen: (_, sink) =>
            sink.success({'product': _product, 'offer': null}),
      ),
    );
    addTearDown(() => messenger.setMockStreamHandler(intents, null));

    final intent = await revfox.purchaseIntents().first;

    expect(intent.product.id, 'pro:monthly');
    expect(intent.offer, isNull);
  });

  test('error code constants are the native wire codes', () {
    expect(RevFoxErrorCode.purchaseNotAllowed, 'purchase_not_allowed');
    expect(
        RevFoxErrorCode.oldSubscriptionNotFound, 'old_subscription_not_found');
    expect(RevFoxErrorCode.unsupportedPlatform, 'unsupported_platform');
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
    final product = (await revfox.getPackage('premium')).products.single;
    expect(product.packageId, 'premium');

    answer = (_) => {'status': 'userCancelled'};
    await revfox.purchase(product);
    expect((calls.last.arguments as Map)['packageId'], 'premium');
  });

  test('getPackages decodes the current package and its products by type',
      () async {
    Map<String, Object?> package(
            String id, List<Map<String, Object?>> products) =>
        {
          'id': id,
          'displayName': null,
          'products': [
            {..._product, 'id': 'pro:monthly', 'packageId': id},
            {..._product, 'id': 'pro:annual', 'packageId': id},
          ],
          'metadata': {'paywall_title': 'Go Pro'},
          'packageProducts': products,
        };
    answer = (_) => {
          'current': 'premium',
          'all': [
            package('premium', [
              {
                'identifier': 'monthly',
                'type': 'MONTHLY',
                'displayName': 'Monthly',
                'storeIds': ['pro:monthly']
              },
              {
                'identifier': 'annual',
                'type': 'ANNUAL',
                'storeIds': ['pro:annual']
              },
              {
                'identifier': 'gift',
                'type': 'SOMETHING_NEW',
                'storeIds': ['pro']
              },
              {
                'identifier': 'six_month',
                'type': 'SIX_MONTH',
                'storeIds': ['pro:six']
              },
            ]),
            package('sale', []),
          ],
        };

    final packages = await revfox.getPackages();

    expect(calls.last.method, 'fetchPackages');
    expect(packages.all.keys, ['premium', 'sale']);
    final current = packages.current!;
    expect(current.id, 'premium');
    expect(current.metadata, {'paywall_title': 'Go Pro'});
    expect(current.monthly?.id, 'pro:monthly');
    expect(current.annual?.id, 'pro:annual');
    // A subscription linked as a whole matches its first base plan.
    expect(current.productWithIdentifier('gift')?.id, 'pro:monthly');
    expect(current.packageProducts[2].type, RevFoxPackageProductType.custom);
    // Linked on the dashboard, but the store did not return it.
    expect(current.sixMonth, isNull);
    expect(packages.all['sale']!.monthly, isNull);
  });

  test('getPackages without a current package', () async {
    answer = (_) => {'all': <Object?>[]};
    final packages = await revfox.getPackages();
    expect(packages.current, isNull);
    expect(packages.all, isEmpty);
  });

  test('isEligibleForIntroOffer asks for the product by id', () async {
    answer = (_) => true;
    final product = decodeProduct({..._product});
    expect(await revfox.isEligibleForIntroOffer(product), isTrue);
    expect(calls.last.method, 'isEligibleForIntroOffer');
    expect((calls.last.arguments as Map)['productId'], product.id);
  });

  test('attributes are sent by field name', () async {
    await revfox.setAttribute('email', 'ada@example.com');
    await revfox.setAttribute('trackingAuthorizationStatus', 'notDetermined');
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
      final a = revfox.customerUpdates().listen((c) => first.add(c.id));
      await pumpEventQueue();
      final b = revfox.customerUpdates().listen((c) => second.add(c.id));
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
