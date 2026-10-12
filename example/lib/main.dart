import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:revfox_flutter/revfox_flutter.dart';

/// A harness for exercising the SDK against a RevFox backend. Mirrors the
/// native iOS and Android examples screen for screen.
void main() => runApp(const ExampleApp());

/// Lets the harness be driven from `flutter run --dart-define=KEY=value`, so
/// the flows can be exercised without tapping through the UI. See the README.
abstract final class Launch {
  static const baseUrl = String.fromEnvironment('REVFOX_BASE_URL');
  static const apiKey = String.fromEnvironment('REVFOX_API_KEY');
  static const customerId = String.fromEnvironment('REVFOX_CUSTOMER_ID');
  static const packageId = String.fromEnvironment('REVFOX_PACKAGE_ID');
  static const logLevel = String.fromEnvironment('REVFOX_LOG_LEVEL');
  static const reset = bool.hasEnvironment('REVFOX_RESET');
  static const autoInitialize = bool.hasEnvironment('REVFOX_AUTO_INITIALIZE');
  static const autoFetchPackage = bool.hasEnvironment(
    'REVFOX_AUTO_FETCH_PACKAGE',
  );
  static const autoPurchase = String.fromEnvironment('REVFOX_AUTO_PURCHASE');

  static String? value(String value) => value.isEmpty ? null : value;
}

/// What the example does natively: wiping the SDK's storage, and logging where
/// the native examples log — the `com.revfox.example` subsystem on iOS, the
/// `RevFoxExample` tag on Android.
abstract final class Harness {
  static const _channel = MethodChannel('com.revfox.example/harness');

  static Future<void> resetLocalState() =>
      _channel.invokeMethod('resetLocalState');

  static void info(String message) => _log('info', message);

  static void warn(String message) => _log('warn', message);

  static void error(String message) => _log('error', message);

  static void _log(String level, String message) => unawaited(
    _channel.invokeMethod('log', {'level': level, 'message': message}),
  );
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'RevFox Example',
    theme: ThemeData(brightness: Brightness.light),
    darkTheme: ThemeData(brightness: Brightness.dark),
    home: const ExampleScreen(),
  );
}

class ExampleScreen extends StatefulWidget {
  const ExampleScreen({super.key});

  @override
  State<ExampleScreen> createState() => _ExampleScreenState();
}

class _ExampleScreenState extends State<ExampleScreen> {
  final _baseUrl = TextEditingController(
    text: Launch.value(Launch.baseUrl) ?? 'http://127.0.0.1:8081',
  );
  final _apiKey = TextEditingController(
    text:
        Launch.value(Launch.apiKey) ??
        (Platform.isIOS ? 'rf_ios_dev_local' : ''),
  );
  final _customerId = TextEditingController(text: Launch.customerId);
  final _packageId = TextEditingController(
    text: Launch.value(Launch.packageId) ?? 'pro',
  );

  RevFoxLogLevel _logLevel = RevFoxLogLevel.values.firstWhere(
    (level) => level.name.toUpperCase() == Launch.logLevel.toUpperCase(),
    orElse: () => RevFoxLogLevel.verbose,
  );

  /// Android only. Which entitlements to read. Sandbox by default: the
  /// harness is for test purchases, and a release build would otherwise read
  /// production and never show them. `null` lets the SDK decide from the
  /// build type.
  RevFoxEnvironment? _environment = RevFoxEnvironment.sandbox;

  String _status = 'Not initialized.';
  bool _isInitialized = false;
  String? _currentCustomerId;
  RevFoxCustomer? _customer;
  RevFoxPackage? _package;
  String _packageStatus = 'No package loaded.';
  String _purchaseStatus = 'No purchase attempted.';
  String? _purchasingProductId;
  String _restoreStatus = 'No restore attempted.';

  StreamSubscription<RevFoxCustomer>? _updates;

  @override
  void initState() {
    super.initState();
    // Everything the SDK has to say, including every request and response.
    RevFox.setLogLevel(_logLevel);

    _updates = RevFox.shared.customerUpdates.listen((update) {
      setState(() {
        _customer = update;
        _status = 'Customer update received.';
      });
      _refreshStatus();
      Harness.info(
        'customer update id=${update.id} anonymous=${update.isAnonymous} '
        'benefits=${update.benefits.join(',')} '
        'purchases=${update.purchases.length}',
      );
    });

    _refreshStatus();
    _runLaunchActions();
  }

  @override
  void dispose() {
    _updates?.cancel();
    for (final field in [_baseUrl, _apiKey, _customerId, _packageId]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _runLaunchActions() async {
    if (Launch.reset) await _resetLocalState();
    if (Launch.autoInitialize) await _initialize();
    if (Launch.autoFetchPackage) await _fetchPackage();
    if (Launch.value(Launch.autoPurchase) case final productId?) {
      final product = _package?.products
          .where((product) => product.id == productId)
          .firstOrNull;
      if (product != null) {
        await _purchase(product);
      } else {
        Harness.warn(
          'auto purchase: no product $productId in the loaded package',
        );
      }
    }
  }

  /// `isInitialized` and `currentCustomerId` live on the native side, so they
  /// are re-read whenever something might have changed them.
  Future<void> _refreshStatus() async {
    final isInitialized = await RevFox.shared.isInitialized;
    final currentCustomerId = await RevFox.shared.currentCustomerId;
    if (!mounted) return;
    setState(() {
      _isInitialized = isInitialized;
      _currentCustomerId = currentCustomerId;
    });
  }

  void _changeLogLevel(RevFoxLogLevel level) {
    setState(() => _logLevel = level);
    RevFox.setLogLevel(level);
  }

  Future<void> _initialize() async {
    await RevFox.setLogLevel(_logLevel);

    try {
      await RevFox.shared.initialize(
        RevFoxConfiguration(
          apiKey: _apiKey.text.trim(),
          baseUrl: _baseUrl.text.trim(),
          customerId: Launch.value(_customerId.text.trim()),
          allowInsecure: true,
          environment: _environment,
        ),
      );
      setState(() => _status = 'Initialized. Waiting for backend sync…');
    } on RevFoxException catch (e) {
      setState(() => _status = 'Failed: ${e.code} — ${e.message}${e.details}');
    }
    await _refreshStatus();
  }

  Future<void> _fetchPackage() async {
    final packageId = _packageId.text.trim();
    setState(() => _packageStatus = 'Fetching $packageId…');
    try {
      final fetched = await RevFox.shared.fetchPackage(packageId);
      setState(() {
        _package = fetched;
        _packageStatus = 'Loaded ${fetched.products.length} product(s).';
      });
      Harness.info(
        'package id=${fetched.id} '
        'products=${fetched.products.map((p) => p.id).join(',')} '
        'prices=${fetched.products.map((p) => p.displayPrice).join(',')}',
      );
    } on RevFoxException catch (e) {
      setState(() {
        _package = null;
        _packageStatus = 'Failed: ${e.code} — ${e.message}${e.details}';
      });
      Harness.error('package fetch failed: ${e.code} ${e.message}');
    }
  }

  Future<void> _purchase(RevFoxProduct product) async {
    setState(() {
      _purchasingProductId = product.id;
      _purchaseStatus = 'Purchasing ${product.id}…';
    });

    try {
      switch (await RevFox.shared.purchase(product)) {
        case RevFoxPurchaseSuccess(:final transaction, :final customer):
          setState(() {
            _purchaseStatus =
                'success · tx ${transaction.id} · type ${transaction.type}\n'
                'benefits: ${customer.benefits.orDash}';
          });
          Harness.info(
            'purchase success product=${product.id} tx=${transaction.id} '
            'env=${transaction.environment} '
            'benefits=${customer.benefits.join(',')} '
            'purchases=${customer.purchases.length}',
          );
        case RevFoxPurchaseCancelled():
          setState(() => _purchaseStatus = 'cancelled');
          Harness.info('purchase cancelled');
        case RevFoxPurchasePending():
          setState(() => _purchaseStatus = 'pending — waiting on approval');
          Harness.info('purchase pending');
      }
    } on RevFoxException catch (e) {
      setState(() {
        _purchaseStatus = 'failed: ${e.code} — ${e.message}${e.details}';
      });
      Harness.error(
        'purchase failed code=${e.code} message=${e.message} userInfo=${e.userInfo}',
      );
    } finally {
      if (mounted) setState(() => _purchasingProductId = null);
    }
  }

  Future<void> _restore() async {
    setState(() => _restoreStatus = 'Restoring…');
    try {
      final customer = await RevFox.shared.restorePurchases();
      setState(() {
        _restoreStatus =
            'restored · ${customer.purchases.length} purchase(s)\n'
            'benefits: ${customer.benefits.orDash}';
      });
      Harness.info(
        'restore success benefits=${customer.benefits.join(',')} '
        'purchases=${customer.purchases.length}',
      );
    } on RevFoxException catch (e) {
      setState(() {
        _restoreStatus = 'failed: ${e.code} — ${e.message}${e.details}';
      });
      Harness.error('restore failed code=${e.code} message=${e.message}');
    }
  }

  /// Wipes what the SDK persists, so an anonymous first launch can be
  /// reproduced without reinstalling the app.
  Future<void> _resetLocalState() async {
    await Harness.resetLocalState();
    setState(() {
      _customer = null;
      _status = 'Local state cleared. Relaunch the app to initialize again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final package = _package;
    final customer = _customer;

    return Scaffold(
      appBar: AppBar(title: const Text('RevFox Example')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Section(
            title: 'Configuration',
            children: [
              _Picker<RevFoxLogLevel>(
                label: 'Log level',
                options: RevFoxLogLevel.values,
                selected: _logLevel,
                describe: (level) => level.name.toUpperCase(),
                onChanged: _changeLogLevel,
              ),
              if (Platform.isAndroid)
                _Picker<RevFoxEnvironment?>(
                  label: 'Environment',
                  options: const [null, ...RevFoxEnvironment.values],
                  selected: _environment,
                  describe: (env) =>
                      env?.name.toUpperCase() ?? 'AUTO (from build type)',
                  onChanged: (env) => setState(() => _environment = env),
                ),
              _Field('Base URL', _baseUrl, keyboardType: TextInputType.url),
              _Field('API key', _apiKey),
              _Field('Customer ID', _customerId, placeholder: 'anonymous'),
            ],
          ),
          _Section(
            footer:
                'Reset clears the stored anonymous ID, API key hash and '
                'cached customer. Relaunch the app afterwards — initialize '
                'only runs once per process.',
            children: [
              FilledButton(
                onPressed: _initialize,
                child: const Text('Initialize'),
              ),
              OutlinedButton(
                onPressed: _resetLocalState,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                child: const Text('Reset local state'),
              ),
            ],
          ),
          _Section(
            title: 'Status',
            children: [
              _Mono(_status),
              _Labeled('isInitialized', '$_isInitialized'),
              _Labeled('currentCustomerId', _currentCustomerId ?? '—'),
            ],
          ),
          _Section(
            title: 'Package',
            children: [
              _Field('Identifier', _packageId, placeholder: 'pro'),
              FilledButton(
                onPressed: _fetchPackage,
                child: const Text('Fetch package'),
              ),
              _Mono(_packageStatus),
            ],
          ),
          if (package != null) ...[
            _Header('Products in ${package.displayName ?? package.id}'),
            for (final product in package.products)
              _ProductRow(
                product: product,
                enabled: _purchasingProductId == null,
                onBuy: () => _purchase(product),
              ),
            _Section(title: 'Purchase', children: [_Mono(_purchaseStatus)]),
          ],
          _Section(
            title: 'Restore',
            children: [
              FilledButton(
                onPressed: _restore,
                child: const Text('Restore purchases'),
              ),
              _Mono(_restoreStatus),
            ],
          ),
          if (customer != null) ...[
            _Section(
              title: 'Customer',
              children: [
                _Labeled('id', customer.id),
                _Labeled('isAnonymous', '${customer.isAnonymous}'),
                _Labeled('benefits', customer.benefits.orDash),
              ],
            ),
            _Header('Purchases (${customer.purchases.length})'),
            for (final purchase in customer.purchases)
              _Card(
                children: [
                  Text(
                    purchase.productId,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  _Caption(
                    '${purchase.store} · active: ${purchase.isActive} · '
                    'renews: ${purchase.willRenew}',
                  ),
                  _Caption(
                    'expires: ${purchase.expiresAt?.toLocal() ?? 'never'}',
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    required this.product,
    required this.enabled,
    required this.onBuy,
  });

  final RevFoxProduct product;
  final bool enabled;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final period = product.subscriptionPeriod;
    final offer = product.introductoryOffer;
    return _Card(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                product.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Text(product.displayPrice),
          ],
        ),
        _Caption(product.id),
        if (product.description.isNotEmpty) _Caption(product.description),
        if (period != null)
          _Caption('every ${period.value} ${period.unit.name}'),
        if (offer != null)
          _Caption(
            'intro: ${wireName(offer.paymentMode)} · '
            '${offer.periodCount}×${offer.period.value} ${offer.period.unit.name}',
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: enabled ? onBuy : null,
            child: Text('Buy ${product.displayPrice}'),
          ),
        ),
      ],
    );
  }
}

// region Form pieces

/// `payAsYouGo` → `PAY_AS_YOU_GO`, as the native examples print it.
String wireName(Enum value) => value.name
    .replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}')
    .toUpperCase();

extension on List<String> {
  String get orDash => isEmpty ? '—' : join(', ');
}

extension on RevFoxException {
  /// What the store or backend said, beyond the SDK's own summary.
  String get details => userInfo.isEmpty
      ? ''
      : '\n${userInfo.entries.map((e) => '${e.key}: ${e.value}').join('\n')}';
}

class _Section extends StatelessWidget {
  const _Section({this.title, this.footer, required this.children});

  final String? title;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title case final title?) _Header(title),
        _Card(children: children),
        if (footer case final footer?) ...[
          const SizedBox(height: 8),
          _Caption(footer),
        ],
      ],
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: children,
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class _Mono extends StatelessWidget {
  const _Mono(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['Menlo'],
    ),
  );
}

class _Labeled extends StatelessWidget {
  const _Labeled(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(label),
      const SizedBox(width: 16),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontFamily: 'monospace',
            fontFamilyFallback: const ['Menlo'],
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ],
  );
}

class _Field extends StatelessWidget {
  const _Field(
    this.label,
    this.controller, {
    this.keyboardType = TextInputType.text,
    this.placeholder,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final String? placeholder;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: keyboardType,
    autocorrect: false,
    enableSuggestions: false,
    textCapitalization: TextCapitalization.none,
    decoration: InputDecoration(
      labelText: label,
      hintText: placeholder,
      border: const OutlineInputBorder(),
    ),
  );
}

class _Picker<T> extends StatelessWidget {
  const _Picker({
    required this.label,
    required this.options,
    required this.selected,
    required this.describe,
    required this.onChanged,
  });

  final String label;
  final List<T> options;
  final T selected;
  final String Function(T) describe;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => DropdownMenu<T>(
    label: Text(label),
    initialSelection: selected,
    expandedInsets: EdgeInsets.zero,
    onSelected: (value) => onChanged(value as T),
    dropdownMenuEntries: [
      for (final option in options)
        DropdownMenuEntry(value: option, label: describe(option)),
    ],
  );
}

// endregion
