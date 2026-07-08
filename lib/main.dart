import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'event_catalog.dart';
import 'protocol_download_stub.dart'
    if (dart.library.html) 'protocol_download_web.dart';

void main() {
  runApp(const ProviderScope(child: MessagingLabApp()));
}

class MessagingLabApp extends StatelessWidget {
  const MessagingLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GoBilly Messaging Lab',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B4D3E)),
        useMaterial3: true,
      ),
      home: const MessagingLabScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class MessagingLabScreen extends ConsumerStatefulWidget {
  const MessagingLabScreen({super.key});

  @override
  ConsumerState<MessagingLabScreen> createState() => _MessagingLabScreenState();
}

class _MessagingLabScreenState extends ConsumerState<MessagingLabScreen> {
  final TextEditingController tenantController = TextEditingController(
    text: 'cs_rest_NTOPQWTSTG_newrest',
  );
  final TextEditingController authTokenController = TextEditingController();
  final TextEditingController baseUrlController = TextEditingController();
  final TextEditingController scopeIdController = TextEditingController(
    text: '117',
  );
  final TextEditingController objectIdController = TextEditingController(
    text: '3',
  );
  final TextEditingController sourceInstanceIdController =
      TextEditingController(text: '117');
  final TextEditingController targetInstanceIdController =
      TextEditingController();
  final TextEditingController searchController = TextEditingController();

  late MessagingEventRow selectedRow;
  late String selectedConsumer;
  String selectedMatrixConsumer = 'RESTAURANT';
  String selectedEnvironment = 'local';
  String searchTerm = '';
  bool matrixRunInProgress = false;
  List<_MatrixDispatchResult> matrixResults = const [];
  final rows = parseMessagingEventCatalog();

  static const Map<String, _EnvironmentPreset> _environmentPresets = {
    'local': _EnvironmentPreset(
      key: 'local',
      label: 'local',
      restaurantBaseUrl: 'http://localhost:9001',
      customerBaseUrl: 'http://localhost:9002',
      adminBaseUrl: 'http://localhost:9003',
      tenant: 'cs_rest_NTOPQWTSTG_newrest',
    ),
    'dev': _EnvironmentPreset(
      key: 'dev',
      label: 'dev',
      restaurantBaseUrl: 'http://d-res-b.gobilly.int:9001',
      customerBaseUrl: 'http://d-cus-b.gobilly.int:9002',
      adminBaseUrl: 'http://d-sat-b.gobilly.int:9003',
      tenant: 'cassandra_dev',
    ),
    'preprod': _EnvironmentPreset(
      key: 'preprod',
      label: 'preprod',
      restaurantBaseUrl: 'http://pp-res-b.gobilly.int:9001',
      customerBaseUrl: 'http://pp-cas-b.gobilly.int:9002',
      adminBaseUrl: 'http://PP-SAT-B.gobilly.int:9003',
      tenant: 'cassandra_pre_prod',
    ),
    'custom': _EnvironmentPreset(
      key: 'custom',
      label: 'custom',
      restaurantBaseUrl: '',
      customerBaseUrl: '',
      adminBaseUrl: '',
      tenant: '',
    ),
  };

  /// Initializes the lab with a valid default row, environment preset, and dispatch defaults.
  @override
  void initState() {
    super.initState();
    selectedRow = rows.first;
    selectedConsumer = selectedRow.consumerOptions.first;
    _applyEnvironmentPreset(selectedEnvironment, forceTenant: true);
    _applyDefaultsFor(selectedRow);
  }

  List<MessagingEventRow> get filteredRows {
    final term = searchTerm.trim().toLowerCase();
    return rows.where((row) {
      final matchesTarget = row.consumerOptions.contains(
        selectedMatrixConsumer,
      );
      final haystack = [
        row.eventId,
        row.producer,
        row.event,
        row.producerUseCase,
        row.consumer,
        row.consumerReaction,
        row.status,
        row.comment,
      ].join(' ').toLowerCase();
      final matchesSearch = term.isEmpty || haystack.contains(term);
      return matchesTarget && matchesSearch;
    }).toList();
  }

  List<MessagingEventRow> get targetRows => rows
      .where((row) => row.consumerOptions.contains(selectedMatrixConsumer))
      .toList();

  /// Renders the messaging lab UI and exposes the explicit dispatch controls.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GoBilly Messaging Lab'),
        backgroundColor: const Color(0xFF1B4D3E),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _card(
                  title: 'Connection',
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: selectedEnvironment,
                        decoration: const InputDecoration(
                          labelText: 'Environment',
                        ),
                        items: _environmentPresets.values
                            .map(
                              (preset) => DropdownMenuItem(
                                value: preset.key,
                                child: Text(preset.label),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            _selectEnvironment(value ?? selectedEnvironment),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: baseUrlController,
                        readOnly: selectedEnvironment != 'custom',
                        decoration: InputDecoration(
                          labelText: selectedEnvironment == 'custom'
                              ? 'Dispatch Base URL'
                              : 'Dispatch Base URL (resolved from environment)',
                          hintText: selectedEnvironment == 'custom'
                              ? 'http://localhost:9001 or http://localhost:9002'
                              : null,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: tenantController,
                        decoration: InputDecoration(
                          labelText: 'X-Tenant Header',
                          hintText: selectedEnvironment == 'local'
                              ? 'set your local tenant'
                              : 'cassandra_pre_prod',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: authTokenController,
                        decoration: InputDecoration(
                          labelText: 'Authorization Bearer Token',
                          hintText: selectedMatrixConsumer == 'SAT'
                              ? 'Required for SAT dispatch via admin backend'
                              : 'Optional',
                        ),
                        obscureText: true,
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: selectedMatrixConsumer,
                        decoration: const InputDecoration(
                          labelText: 'Matrix Target Consumer',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'RESTAURANT',
                            child: Text('RESTAURANT'),
                          ),
                          DropdownMenuItem(
                            value: 'KITCHEN_TOOL',
                            child: Text('KITCHEN_TOOL'),
                          ),
                          DropdownMenuItem(
                            value: 'CUSTOMER',
                            child: Text('CUSTOMER'),
                          ),
                          DropdownMenuItem(value: 'SAT', child: Text('SAT')),
                        ],
                        onChanged: (value) => _selectMatrixConsumer(
                          value ?? selectedMatrixConsumer,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _card(
                  title: 'Reviewed Event Catalog',
                  child: Column(
                    children: [
                      TextField(
                        controller: searchController,
                        decoration: const InputDecoration(
                          labelText: 'Search events',
                          hintText:
                              '13, ORDER_UPDATE, CALL_WAITER, PAYMENT_UPDATE',
                        ),
                        onChanged: (value) =>
                            setState(() => searchTerm = value),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 440,
                        child: _EventCatalogTable(
                          rows: filteredRows,
                          selectedKey: selectedRow.key,
                          onSelected: (row) => setState(() {
                            selectedRow = row;
                            _applyDefaultsFor(row);
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _card(
                  title: 'Explicit Dispatch Envelope',
                  child: Column(
                    children: [
                      _readOnlyField('Event Id', selectedRow.eventId),
                      _readOnlyField('Producer', selectedRow.producer),
                      _readOnlyField('Event', selectedRow.event),
                      _readOnlyField(
                        'Producer Use Case',
                        selectedRow.producerUseCase,
                      ),
                      _readOnlyField(
                        'Consumer Reaction',
                        selectedRow.consumerReaction,
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: selectedConsumer,
                        decoration: const InputDecoration(
                          labelText: 'Explicit Dispatch Consumer',
                        ),
                        items: selectedRow.consumerOptions
                            .map(
                              (consumer) => DropdownMenuItem(
                                value: consumer,
                                child: Text(consumer),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setState(
                          () => selectedConsumer = value ?? selectedConsumer,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: scopeIdController,
                        decoration: const InputDecoration(
                          labelText: 'Scope ID',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: objectIdController,
                        decoration: const InputDecoration(
                          labelText: 'Object ID',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: sourceInstanceIdController,
                        decoration: const InputDecoration(
                          labelText: 'Source Instance ID',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: targetInstanceIdController,
                        decoration: const InputDecoration(
                          labelText: 'Target Instance ID (optional)',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                Center(
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    alignment: WrapAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: matrixRunInProgress ? null : _fireTrigger,
                        icon: const Icon(Icons.bolt),
                        label: const Text('FIRE EVENT'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade800,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 48,
                            vertical: 18,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: matrixRunInProgress
                            ? null
                            : _selectAndFireEventPing,
                        icon: const Icon(Icons.network_ping),
                        label: const Text('SEND EVENT_PING'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 18,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: matrixRunInProgress
                            ? null
                            : _selectAndFirePrintJob,
                        icon: const Icon(Icons.print),
                        label: const Text('SEND PRINT_JOB'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 18,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: matrixRunInProgress
                            ? null
                            : _runTargetMatrix,
                        icon: matrixRunInProgress
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.playlist_add_check_circle),
                        label: const Text('RUN TARGET CONSUMER MATRIX'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1B4D3E),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (selectedMatrixConsumer == 'RESTAURANT' ||
                    matrixResults.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _card(
                    title: 'Matrix Verification',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            _summaryChip('Target Rows', '${targetRows.length}'),
                            _summaryChip(
                              'Target Consumer',
                              selectedMatrixConsumer,
                            ),
                            _summaryChip(
                              'Dispatched',
                              '${matrixResults.where((result) => result.success).length}/${matrixResults.length}',
                            ),
                            _summaryChip(
                              'Failed',
                              '${matrixResults.where((result) => !result.success).length}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          selectedMatrixConsumer == 'RESTAURANT'
                              ? 'This verifies dispatch acceptance and the exact Restaurant listener channel each event should hit. Arrival still needs to be confirmed in Restaurant logs.'
                              : selectedMatrixConsumer == 'SAT'
                              ? 'This verifies dispatch acceptance and the exact SAT listener channel and receive log to confirm in the SAT frontend console.'
                              : 'This verifies dispatch acceptance for the selected target consumer.',
                          style: const TextStyle(color: Colors.black87),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 360,
                          child: _MatrixResultsTable(results: matrixResults),
                        ),
                        if (matrixResults.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _copyMatrixProtocol,
                                icon: const Icon(Icons.content_copy),
                                label: const Text('COPY TEST PROTOCOL'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _downloadMatrixProtocol,
                                icon: const Icon(Icons.download),
                                label: const Text('DOWNLOAD TEST PROTOCOL'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Center(
                  child: Text(
                    'Choose the environment and target consumer. The matrix run executes all catalog rows for that selected consumer.',
                    style: TextStyle(
                      fontStyle: FontStyle.italic,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card({required String title, required Widget child}) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1B4D3E),
              ),
            ),
            const Divider(),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _readOnlyField(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        child: Text(value.isEmpty ? '-' : value),
      ),
    );
  }

  Widget _summaryChip(String label, String value) {
    return Chip(
      label: Text('$label: $value'),
      backgroundColor: const Color(0xFFE5F0EC),
      side: BorderSide.none,
    );
  }

  /// Loads the dedicated EVENT_PING catalog row and sends it through the existing dispatch path.
  Future<void> _selectAndFireEventPing() async {
    await _selectAndFireCatalogEvent(
      eventName: 'EVENT_PING',
      unavailableMessage: 'EVENT_PING is not available in the catalog.',
    );
  }

  /// Loads the dedicated PRINT_JOB catalog row and sends it through the existing dispatch path.
  Future<void> _selectAndFirePrintJob() async {
    await _selectAndFireCatalogEvent(
      eventName: 'PRINT_JOB',
      unavailableMessage: 'PRINT_JOB is not available in the catalog.',
    );
  }

  /// Loads one catalog event by name and dispatches it through the standard explicit send path.
  Future<void> _selectAndFireCatalogEvent({
    required String eventName,
    required String unavailableMessage,
  }) async {
    final targetRow = rows.cast<MessagingEventRow?>().firstWhere(
      (row) => row?.event == eventName,
      orElse: () => null,
    );
    if (targetRow == null) {
      _status(unavailableMessage);
      return;
    }

    setState(() {
      selectedRow = targetRow;
      _applyDefaultsFor(targetRow, alignExplicitConsumerWithMatrix: true);
    });

    await _fireTrigger();
  }

  /// Applies the default envelope values for the currently selected event row.
  void _applyDefaultsFor(
    MessagingEventRow row, {
    bool alignExplicitConsumerWithMatrix = false,
  }) {
    selectedConsumer =
        alignExplicitConsumerWithMatrix &&
            row.consumerOptions.contains(selectedMatrixConsumer)
        ? selectedMatrixConsumer
        : row.consumerOptions.first;
    _syncResolvedBaseUrl();
    scopeIdController.text = _defaultScopeFor(row.event);
    objectIdController.text = _defaultObjectFor(row.event);
    sourceInstanceIdController.text = _defaultSourceInstanceFor(row.producer);
    targetInstanceIdController.text = _defaultTargetInstanceFor(
      row.event,
      selectedConsumer,
    );
  }

  void _selectMatrixConsumer(String targetConsumer) {
    final matchingRows = rows
        .where((row) => row.consumerOptions.contains(targetConsumer))
        .toList();
    if (matchingRows.isEmpty) {
      setState(() {
        selectedMatrixConsumer = targetConsumer;
      });
      return;
    }
    setState(() {
      selectedMatrixConsumer = targetConsumer;
      if (!selectedRow.consumerOptions.contains(targetConsumer)) {
        selectedRow = matchingRows.first;
      }
      _applyDefaultsFor(selectedRow);
    });
  }

  void _selectEnvironment(String environment) {
    setState(() {
      selectedEnvironment = environment;
      _applyEnvironmentPreset(environment, forceTenant: environment != 'local');
      _syncResolvedBaseUrl();
    });
  }

  void _applyEnvironmentPreset(
    String environment, {
    required bool forceTenant,
  }) {
    final preset =
        _environmentPresets[environment] ?? _environmentPresets['custom'];
    if (preset == null) {
      return;
    }
    if (forceTenant && preset.tenant.isNotEmpty) {
      tenantController.text = preset.tenant;
    }
    if (environment == 'custom') {
      return;
    }
    _syncResolvedBaseUrl();
  }

  void _syncResolvedBaseUrl() {
    if (selectedEnvironment == 'custom') {
      return;
    }
    final preset = _environmentPresets[selectedEnvironment];
    if (preset == null) {
      return;
    }
    baseUrlController.text = _resolveBaseUrlForProducer(
      preset,
      selectedRow.producer,
    );
  }

  Future<void> _fireTrigger() async {
    final tenant = tenantController.text.trim();
    final scopeId = scopeIdController.text.trim();
    final baseUrl = baseUrlController.text.trim().replaceAll(RegExp(r'/$'), '');
    if (tenant.isEmpty || scopeId.isEmpty || baseUrl.isEmpty) {
      _status('Tenant, base URL, and scope ID are required.');
      return;
    }

    final objectId = objectIdController.text.trim();
    final sourceInstanceId = sourceInstanceIdController.text.trim();
    final targetInstanceId = targetInstanceIdController.text.trim();
    final restaurantId = _restaurantIdFor(selectedRow.event, scopeId);
    final authToken = authTokenController.text.trim();
    final fieldError = _validateDispatchFields(
      producer: selectedRow.producer,
      tenant: tenant,
      authToken: authToken,
    );
    if (fieldError != null) {
      _status(fieldError);
      return;
    }
    setState(() {
      matrixRunInProgress = true;
    });

    final result = await _dispatchRow(
      row: selectedRow,
      consumer: selectedConsumer,
      tenant: tenant,
      baseUrl: baseUrl,
      scopeId: scopeId,
      restaurantId: restaurantId,
      objectId: objectId,
      sourceInstanceId: sourceInstanceId,
      targetInstanceId: targetInstanceId,
      authToken: authToken,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      matrixRunInProgress = false;
      matrixResults = [result];
      selectedMatrixConsumer = selectedConsumer;
    });

    if (result.success) {
      _status(
        'Trigger fired: ${selectedRow.producer} -> $selectedConsumer / ${selectedRow.event}',
      );
      return;
    }
    _status(result.statusText);
  }

  Future<void> _runTargetMatrix() async {
    final tenant = tenantController.text.trim();
    if (tenant.isEmpty) {
      _status('Tenant is required.');
      return;
    }
    final authToken = authTokenController.text.trim();
    final satFieldError = _validateDispatchFields(
      producer: 'SAT',
      tenant: tenant,
      authToken: authToken,
      onlyIfProducerMatches: targetRows.any((row) => row.producer == 'SAT'),
    );
    if (satFieldError != null) {
      _status(satFieldError);
      return;
    }

    final matrixRows = List<MessagingEventRow>.from(targetRows)
      ..sort(
        (left, right) =>
            int.parse(left.eventId).compareTo(int.parse(right.eventId)),
      );

    if (matrixRows.isEmpty) {
      _status('No events available for $selectedMatrixConsumer.');
      return;
    }

    setState(() {
      matrixRunInProgress = true;
      matrixResults = const [];
    });

    for (final row in matrixRows) {
      final scopeId = _defaultScopeFor(row.event);
      final objectId = _defaultObjectFor(row.event);
      final sourceInstanceId = _defaultSourceInstanceFor(row.producer);
      final targetInstanceId = _defaultTargetInstanceFor(
        row.event,
        selectedMatrixConsumer,
      );
      final restaurantId = _restaurantIdFor(row.event, scopeId);
      final baseUrl = _resolveBaseUrlForProducer(
        _environmentPresets[selectedEnvironment] ??
            _environmentPresets['custom']!,
        row.producer,
      ).trim();

      final result = await _dispatchRow(
        tenant: tenant,
        row: row,
        consumer: selectedMatrixConsumer,
        baseUrl: baseUrl,
        scopeId: scopeId,
        restaurantId: restaurantId,
        objectId: objectId,
        sourceInstanceId: sourceInstanceId,
        targetInstanceId: targetInstanceId,
        authToken: authToken,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        matrixResults = [...matrixResults, result];
      });

      await Future<void>.delayed(const Duration(milliseconds: 250));
    }

    if (!mounted) {
      return;
    }

    setState(() {
      matrixRunInProgress = false;
    });

    _status(
      'Matrix run finished for $selectedMatrixConsumer: ${matrixResults.length} events.',
    );
  }

  Future<_MatrixDispatchResult> _dispatchRow({
    required String tenant,
    required MessagingEventRow row,
    required String consumer,
    required String baseUrl,
    required String scopeId,
    required String restaurantId,
    required String objectId,
    required String sourceInstanceId,
    required String targetInstanceId,
    required String authToken,
  }) async {
    if (baseUrl.isEmpty || scopeId.isEmpty) {
      return _MatrixDispatchResult(
        eventId: row.eventId,
        producer: row.producer,
        event: row.event,
        scopeId: scopeId,
        expectedChannel: _expectedListenerChannel(row, consumer, scopeId),
        expectedRecvLog: _expectedRecvLog(row, consumer, scopeId),
        success: false,
        statusText: 'Missing base URL or scope ID',
      );
    }

    final payload = _buildPayload(
      row: row,
      consumer: consumer,
      scopeId: scopeId,
      restaurantId: restaurantId,
      objectId: objectId,
      sourceInstanceId: sourceInstanceId,
      targetInstanceId: targetInstanceId,
    );

    final url = Uri.parse(
      _resolveDispatchUrl(baseUrl.replaceAll(RegExp(r'/$'), ''), row.producer),
    );

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'X-Tenant': tenant,
          if (authToken.isNotEmpty) 'Authorization': 'Bearer $authToken',
        },
        body: jsonEncode(payload),
      );

      final success =
          response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 204;
      final body = response.body.trim();
      return _MatrixDispatchResult(
        eventId: row.eventId,
        producer: row.producer,
        event: row.event,
        scopeId: scopeId,
        expectedChannel: _expectedListenerChannel(row, consumer, scopeId),
        expectedRecvLog: _expectedRecvLog(row, consumer, scopeId),
        success: success,
        statusText: success
            ? 'HTTP ${response.statusCode}'
            : 'HTTP ${response.statusCode}${body.isEmpty ? '' : ': ${_shorten(body)}'}',
      );
    } catch (e) {
      return _MatrixDispatchResult(
        eventId: row.eventId,
        producer: row.producer,
        event: row.event,
        scopeId: scopeId,
        expectedChannel: _expectedListenerChannel(row, consumer, scopeId),
        expectedRecvLog: _expectedRecvLog(row, consumer, scopeId),
        success: false,
        statusText: 'Error: $e',
      );
    }
  }

  /// Builds the single explicit dispatch payload used by both manual fire and test shortcuts.
  Map<String, dynamic> _buildPayload({
    required MessagingEventRow row,
    required String consumer,
    required String scopeId,
    required String restaurantId,
    required String objectId,
    required String sourceInstanceId,
    required String targetInstanceId,
  }) {
    final kitchenId = _defaultKitchenIdFor(
      row: row,
      consumer: consumer,
      sourceInstanceId: sourceInstanceId,
      targetInstanceId: targetInstanceId,
    );
    final dispatchEvent = _dispatchEventFor(row, consumer);
    final eventCode = _eventCodeFor(row, dispatchEvent);
    final payload = <String, dynamic>{
      'sourceApplication': row.producer,
      'sourceInstanceId': sourceInstanceId,
      'targetApplication': consumer,
      'event': dispatchEvent,
      'scopeId': scopeId,
      'contentObject': {
        'triggerTag': row.event,
        'eventCode': eventCode,
        'status': _statusValueFor(row, consumer),
        'scopeId': scopeId,
        'objectId': objectId,
        'restaurantId': restaurantId,
        'restId': restaurantId,
        'visitId': objectId,
        'tableId': objectId,
        'customerId': objectId,
        'empId': objectId,
        'kitchenId': kitchenId,
        'adminId': _adminIdFor(sourceInstanceId),
        'timeStamp': DateTime.now().millisecondsSinceEpoch,
      },
    };

    if (targetInstanceId.isNotEmpty) {
      payload['targetInstanceId'] = targetInstanceId;
    }
    payload['restaurantId'] = restaurantId;
    return payload;
  }

  String _restaurantIdFor(String event, String scopeId) {
    if (scopeId.toUpperCase() != 'GLOBAL') {
      return scopeId;
    }
    return '117';
  }

  String _expectedListenerChannel(
    MessagingEventRow row,
    String consumer,
    String scopeId,
  ) {
    if (consumer == 'RESTAURANT') {
      if (row.producer == 'SAT') {
        if (const {
          'PAYMENT_UPDATE',
          'KITCHEN_MODULE_UPDATE',
        }.contains(row.event)) {
          return '${_restaurantGlobalCollection()}/GLOBAL__SAT__GLOBAL_SETTINGS_UPDATE';
        }
        return '${_restaurantMasterdataCollection()}/${scopeId}__SAT__MASTERDATA_UPDATE';
      }
      return '${_restaurantLocalCollection()}/$scopeId';
    }
    if (consumer == 'KITCHEN_TOOL') {
      if (row.producer == 'SAT') {
        if (row.event == 'KITCHEN_MODULE_UPDATE') {
          return '${_kitchenGlobalCollection()}/GLOBAL__SAT__GLOBAL_SETTINGS_UPDATE';
        }
        return '${_kitchenMasterdataCollection()}/${scopeId}__SAT__MASTERDATA_UPDATE';
      }
      if (row.event == 'ORDER_UPDATE') {
        return '${_kitchenOrderCollection()}/${scopeId}__${row.producer}__2__ORDER_UPDATE';
      }
      if (row.event == 'PRODUCT_UPDATE') {
        return '${_kitchenProductCollection()}/${scopeId}__${row.producer}__PRODUCT_UPDATE';
      }
    }
    if (consumer == 'SAT') {
      return '${_satCollection()}/1';
    }
    return '-';
  }

  String _expectedRecvLog(
    MessagingEventRow row,
    String consumer,
    String scopeId,
  ) {
    if (consumer == 'RESTAURANT') {
      final channelId = row.producer == 'SAT'
          ? (const {
                  'PAYMENT_UPDATE',
                  'KITCHEN_MODULE_UPDATE',
                }.contains(row.event)
                ? 'GLOBAL'
                : 'RESTAURANT:$scopeId')
          : scopeId;
      return 'RECV Producer=${row.producer} Event=${row.event} ChannelId=$channelId';
    }
    if (consumer == 'KITCHEN_TOOL') {
      final channelId = row.producer == 'SAT'
          ? (row.event == 'KITCHEN_MODULE_UPDATE'
                ? 'GLOBAL'
                : 'RESTAURANT:$scopeId')
          : scopeId;
      return 'Receive Event App=KITCHEN_TOOL SourceApp=${row.producer} Event=${row.event} ScopeId=$channelId';
    }
    if (consumer == 'SAT') {
      final dispatchEvent = _dispatchEventFor(row, consumer);
      return 'Receive Event App=SAT SourceApp=${row.producer} Event=$dispatchEvent Channel=${_satCollection()}/1';
    }
    return '-';
  }

  String _restaurantLocalCollection() =>
      'restaurants${_environmentCollectionSuffix()}';

  String _restaurantMasterdataCollection() =>
      'restaurant_masterdata_updates${_environmentCollectionSuffix()}';

  String _restaurantGlobalCollection() =>
      'restaurant_global_updates${_environmentCollectionSuffix()}';

  String _kitchenMasterdataCollection() =>
      'kitchen_masterdata_updates${_environmentCollectionSuffix()}';

  String _kitchenGlobalCollection() =>
      'kitchen_global_updates${_environmentCollectionSuffix()}';

  String _kitchenOrderCollection() =>
      'kitchen_order_updates${_environmentCollectionSuffix()}';

  String _kitchenProductCollection() =>
      'kitchen_product_updates${_environmentCollectionSuffix()}';

  String _satCollection() => 'sat${_environmentCollectionSuffix()}';

  String _environmentCollectionSuffix() {
    switch (selectedEnvironment) {
      case 'local':
        return '_local';
      case 'dev':
        return '_dev';
      case 'preprod':
        return '_pre_prod';
      case 'custom':
      default:
        return '';
    }
  }

  String _shorten(String value) {
    if (value.length <= 120) {
      return value;
    }
    return '${value.substring(0, 117)}...';
  }

  String _buildMatrixProtocol() {
    final generatedAt = DateTime.now().toIso8601String();
    final tenant = tenantController.text.trim();
    final baseUrl = baseUrlController.text.trim();
    final successCount = matrixResults.where((result) => result.success).length;
    final failureCount = matrixResults.length - successCount;
    final buffer = StringBuffer()
      ..writeln('GoBilly Messaging Lab Protocol')
      ..writeln('GeneratedAt: $generatedAt')
      ..writeln('Environment: $selectedEnvironment')
      ..writeln('TargetConsumer: $selectedMatrixConsumer')
      ..writeln('Tenant: $tenant')
      ..writeln('DispatchBaseUrl: $baseUrl')
      ..writeln('Rows: ${matrixResults.length}')
      ..writeln('Succeeded: $successCount')
      ..writeln('Failed: $failureCount')
      ..writeln('');

    for (final result in matrixResults) {
      buffer
        ..writeln(
          '[${result.eventId}] ${result.producer} -> $selectedMatrixConsumer :: ${result.event}',
        )
        ..writeln('ScopeId: ${result.scopeId}')
        ..writeln('Dispatch: ${result.statusText}')
        ..writeln('ExpectedChannel: ${result.expectedChannel}')
        ..writeln('ExpectedRecv: ${result.expectedRecvLog}')
        ..writeln('');
    }

    return buffer.toString().trimRight();
  }

  Future<void> _copyMatrixProtocol() async {
    if (matrixResults.isEmpty) {
      _status('No matrix protocol available yet.');
      return;
    }
    final protocol = _buildMatrixProtocol();
    await Clipboard.setData(ClipboardData(text: protocol));
    _status('Test protocol copied to clipboard.');
  }

  void _downloadMatrixProtocol() {
    if (matrixResults.isEmpty) {
      _status('No matrix protocol available yet.');
      return;
    }
    final protocol = _buildMatrixProtocol();
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final fileName =
        'messaging_lab_${selectedMatrixConsumer.toLowerCase()}_$timestamp.txt';
    try {
      downloadProtocolText(protocol, fileName);
      _status('Test protocol download started.');
    } on UnsupportedError {
      _status(
        'Download is only supported on Flutter web. Use Copy Test Protocol.',
      );
    } catch (e) {
      _status('Failed to download test protocol: $e');
    }
  }

  String _resolveDispatchUrl(String baseUrl, String producer) {
    if (producer == 'CUSTOMER' || producer == 'SAT') {
      return '$baseUrl/messaging/dispatch';
    }
    return '$baseUrl/api/v1/messaging/dispatch';
  }

  String _resolveBaseUrlForProducer(
    _EnvironmentPreset preset,
    String producer,
  ) {
    if (producer == 'CUSTOMER') {
      return preset.customerBaseUrl;
    }
    if (producer == 'SAT') {
      return preset.adminBaseUrl;
    }
    return preset.restaurantBaseUrl;
  }

  String _defaultScopeFor(String event) {
    final normalized = event.toLowerCase();
    if (normalized.contains('payment_update') ||
        normalized.contains('module_update')) {
      return 'GLOBAL';
    }
    return '117';
  }

  String _defaultObjectFor(String event) {
    final normalized = event.toLowerCase();
    if (normalized.contains('visit') ||
        normalized.contains('checkout') ||
        normalized.contains('table')) {
      return '3';
    }
    if (normalized.contains('kitchen')) {
      return '2';
    }
    if (normalized.contains('employee')) {
      return '1';
    }
    if (normalized.contains('product')) {
      return '1';
    }
    return '';
  }

  String _defaultKitchenIdFor({
    required MessagingEventRow row,
    required String consumer,
    required String sourceInstanceId,
    required String targetInstanceId,
  }) {
    if (consumer == 'KITCHEN_TOOL' && targetInstanceId.isNotEmpty) {
      return targetInstanceId;
    }
    if (row.producer == 'KITCHEN_TOOL' && sourceInstanceId.isNotEmpty) {
      return sourceInstanceId;
    }
    if (row.event.contains('KITCHEN') || row.event.contains('ORDER')) {
      return '2';
    }
    return '';
  }

  String _defaultSourceInstanceFor(String producer) {
    switch (producer) {
      case 'CUSTOMER':
        return '2';
      case 'KITCHEN_TOOL':
        return '2';
      case 'SAT':
        return 'admin:lab';
      case 'RESTAURANT':
      default:
        return '117';
    }
  }

  String _defaultTargetInstanceFor(String event, String consumer) {
    final normalized = event.toLowerCase();
    if (consumer == 'SAT') {
      return '1';
    }
    if (consumer == 'KITCHEN_TOOL') {
      return '2';
    }
    if (normalized.contains('visit') ||
        normalized.contains('checkout') ||
        normalized.contains('table')) {
      return '3';
    }
    return '';
  }

  void _status(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String? _validateDispatchFields({
    required String producer,
    required String tenant,
    required String authToken,
    bool onlyIfProducerMatches = true,
  }) {
    if (_looksLikeJwt(tenant)) {
      return 'JWT detected in X-Tenant Header. Keep tenant as cs_rest_NTOPQWTSTG_newrest and paste the JWT into Authorization Bearer Token.';
    }
    if (onlyIfProducerMatches && producer == 'SAT' && authToken.isEmpty) {
      return 'SAT dispatch requires Authorization Bearer Token.';
    }
    return null;
  }

  bool _looksLikeJwt(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    final parts = trimmed.split('.');
    return parts.length == 3 && parts.every((part) => part.isNotEmpty);
  }

  String _dispatchEventFor(MessagingEventRow row, String consumer) {
    if (consumer != 'SAT') {
      return row.event;
    }
    switch (row.event) {
      case 'LICENSE_DEACTIVATE':
        return 'LICENSE-DEACTIVATE';
      case 'CUSTOMER_UPDATE':
        return 'CUSTOMER-UPDATE';
      case 'CUSTOMER_DEACTIVATE':
        return 'CUSTOMER-DEACTIVATE';
      case 'EMPLOYEE_UPDATE':
        return 'EMPLOYEE-UPDATE';
      case 'EMPLOYEE_DEACTIVATE':
        return 'EMPLOYEE-DEACTIVATE';
      case 'KITCHEN_UPDATE':
      case 'KITCHEN_DEACTIVATE':
        return 'KITCHEN-UPDATE';
      case 'RESTAURANT_UPDATE':
        return 'RESTAURANT-UPDATE';
      case 'RESTAURANT_DEACTIVATE':
        return 'RESTAURANT-DEACTIVATE';
      case 'PAYMENT_UPDATE':
        return 'UPDATE-GLOBAL-REST-PAYMENT';
      case 'KITCHEN_MODULE_UPDATE':
        return 'UPDATE-GLOBAL-KITCHEN-STATUS';
      default:
        return row.event;
    }
  }

  /// Returns the dialog message carried inside the payload for events that need a readable message.
  String _eventCodeFor(MessagingEventRow row, String dispatchEvent) {
    if (row.event == 'EVENT_PING') {
      return 'Event Ping received.';
    }
    return dispatchEvent;
  }

  Object _statusValueFor(MessagingEventRow row, String consumer) {
    if (consumer != 'SAT') {
      return row.event;
    }
    switch (row.event) {
      case 'CUSTOMER_DEACTIVATE':
      case 'EMPLOYEE_DEACTIVATE':
      case 'KITCHEN_DEACTIVATE':
      case 'LICENSE_DEACTIVATE':
      case 'RESTAURANT_DEACTIVATE':
        return false;
      case 'PAYMENT_UPDATE':
      case 'KITCHEN_MODULE_UPDATE':
        return true;
      default:
        return true;
    }
  }

  String _adminIdFor(String sourceInstanceId) {
    final normalized = sourceInstanceId.trim();
    if (normalized.isEmpty) {
      return 'admin';
    }
    final parts = normalized.split(':');
    return parts.first.trim().isEmpty ? normalized : parts.first.trim();
  }
}

class _EnvironmentPreset {
  const _EnvironmentPreset({
    required this.key,
    required this.label,
    required this.restaurantBaseUrl,
    required this.customerBaseUrl,
    required this.adminBaseUrl,
    required this.tenant,
  });

  final String key;
  final String label;
  final String restaurantBaseUrl;
  final String customerBaseUrl;
  final String adminBaseUrl;
  final String tenant;
}

class _EventCatalogTable extends StatelessWidget {
  const _EventCatalogTable({
    required this.rows,
    required this.selectedKey,
    required this.onSelected,
  });

  final List<MessagingEventRow> rows;
  final String selectedKey;
  final ValueChanged<MessagingEventRow> onSelected;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFFE5F0EC)),
            columns: const [
              DataColumn(label: Text('Id')),
              DataColumn(label: Text('Producer')),
              DataColumn(label: Text('Event')),
              DataColumn(label: Text('Consumers')),
              DataColumn(label: Text('Use Case')),
              DataColumn(label: Text('Status')),
            ],
            rows: rows.map((row) {
              final selected = row.key == selectedKey;
              return DataRow(
                selected: selected,
                color: WidgetStateProperty.resolveWith(
                  (_) => selected ? const Color(0xFFD9EDE5) : null,
                ),
                onSelectChanged: (_) => onSelected(row),
                cells: [
                  DataCell(Text(row.eventId)),
                  DataCell(Text(row.producer)),
                  DataCell(Text(row.event)),
                  DataCell(
                    SizedBox(
                      width: 220,
                      child: Text(row.consumer.replaceAll('\n', ', ')),
                    ),
                  ),
                  DataCell(
                    SizedBox(width: 360, child: Text(row.producerUseCase)),
                  ),
                  DataCell(Text(row.status.isEmpty ? '-' : row.status)),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _MatrixDispatchResult {
  const _MatrixDispatchResult({
    required this.eventId,
    required this.producer,
    required this.event,
    required this.scopeId,
    required this.expectedChannel,
    required this.expectedRecvLog,
    required this.success,
    required this.statusText,
  });

  final String eventId;
  final String producer;
  final String event;
  final String scopeId;
  final String expectedChannel;
  final String expectedRecvLog;
  final bool success;
  final String statusText;
}

class _MatrixResultsTable extends StatelessWidget {
  const _MatrixResultsTable({required this.results});

  final List<_MatrixDispatchResult> results;

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) {
      return const Center(child: Text('No matrix run yet.'));
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFFE5F0EC)),
            columns: const [
              DataColumn(label: Text('Id')),
              DataColumn(label: Text('Producer')),
              DataColumn(label: Text('Event')),
              DataColumn(label: Text('Scope')),
              DataColumn(label: Text('Expected Channel')),
              DataColumn(label: Text('Expected RECV')),
              DataColumn(label: Text('Dispatch')),
            ],
            rows: results.map((result) {
              final color = result.success
                  ? const Color(0xFFD9EDE5)
                  : const Color(0xFFFDE7E9);
              return DataRow(
                color: WidgetStateProperty.all(color),
                cells: [
                  DataCell(Text(result.eventId)),
                  DataCell(Text(result.producer)),
                  DataCell(Text(result.event)),
                  DataCell(Text(result.scopeId)),
                  DataCell(
                    SizedBox(width: 300, child: Text(result.expectedChannel)),
                  ),
                  DataCell(
                    SizedBox(width: 260, child: Text(result.expectedRecvLog)),
                  ),
                  DataCell(
                    SizedBox(width: 240, child: Text(result.statusText)),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
