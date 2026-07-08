class MessagingEventRow {
  const MessagingEventRow({
    required this.eventId,
    required this.producer,
    required this.event,
    required this.producerUseCase,
    required this.consumer,
    required this.consumerReaction,
    required this.status,
    required this.comment,
  });

  final String eventId;
  final String producer;
  final String event;
  final String producerUseCase;
  final String consumer;
  final String consumerReaction;
  final String status;
  final String comment;

  List<String> get consumerOptions => consumer
      .split(RegExp(r'[\n,]+'))
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList();

  String get key => eventId;
}

List<MessagingEventRow> parseMessagingEventCatalog() {
  final lines = _messagingMatrixTsv
      .trim()
      .split('\n')
      .map((line) => line.trimRight())
      .where((line) => line.isNotEmpty)
      .toList();
  if (lines.isEmpty) {
    return const [];
  }

  final rows = <MessagingEventRow>[];
  for (final line in lines.skip(1)) {
    final cells = line.split('\t');
    while (cells.length < 8) {
      cells.add('');
    }
    rows.add(
      MessagingEventRow(
        eventId: cells[0].trim(),
        producer: cells[1].trim(),
        event: cells[2].trim(),
        producerUseCase: cells[3].trim(),
        consumer: cells[4].replaceAll(r'\n', '\n').trim(),
        consumerReaction: cells[5].replaceAll(r'\n', '\n').trim(),
        status: cells[6].trim(),
        comment: cells[7].trim(),
      ),
    );
  }
  return rows;
}

const _messagingMatrixTsv = r'''
Event-Id	Producer	Event	Producer Use Case	Consumer	Consumer Reaction	Status	Comment
1	CUSTOMER	CALL_STOP	customer stops waiter call	RESTAURANT	refresh waiter call		
2	CUSTOMER	CALL_WAITER	customer calls waiter	RESTAURANT	refresh waiter call		
3	CUSTOMER	CHECKOUT_INITIATED	customer requests checkout	RESTAURANT, CUSTOMER	update checkout state		merged local + routed checkout initiation
4	CUSTOMER	ORDER_UPDATE	customer-originated order changes	RESTAURANT	refresh order		
5	CUSTOMER	VISIT_UPDATE	customer enters or exits table or queue	RESTAURANT, CUSTOMER	refresh visit and waiting state		merged VISIT_NEW + VISIT_DELETE
6	CUSTOMER	WAITING_QUEUE_UPDATE	customer joins or leaves waiting queue	RESTAURANT, CUSTOMER	update waiting state		
7	KITCHEN_TOOL	PRODUCT_UPDATE	KitchenTool Admin -> Stock changes sold-out / in-stock state	RESTAURANT, KITCHEN_TOOL, CUSTOMER	refresh product lists and stock state		merged product stock notifications
8	KITCHEN_TOOL	ORDER_UPDATE	kitchen changes an order status	RESTAURANT, KITCHEN_TOOL, CUSTOMER	refresh order		
9	RESTAURANT	CALL_STOP	restaurant stops active waiter call	CUSTOMER, RESTAURANT	refresh waiter call		
10	RESTAURANT	CHECKOUT_COMPLETE	restaurant completes checkout	CUSTOMER, RESTAURANT	clear visit and checkout state		
11	RESTAURANT	CHECKOUT_INITIATED	restaurant starts checkout	CUSTOMER, RESTAURANT	update checkout state		
12	RESTAURANT	KITCHEN_UPDATE	restaurant-side kitchen masterdata changes	RESTAURANT	refresh kitchen data		
13	RESTAURANT	ORDER_UPDATE	waiter creates or changes an order	RESTAURANT, KITCHEN_TOOL, CUSTOMER	refresh order		
14	RESTAURANT	PRODUCT_UPDATE	Restaurant Admin -> Stock changes sold-out / in-stock state	RESTAURANT, KITCHEN_TOOL, CUSTOMER	refresh product lists and stock state		
15	RESTAURANT	TABLE_UPDATE	restaurant assigns or switches table	CUSTOMER, RESTAURANT	refresh visit and table state		merged TABLE_ASSIGNED + TABLE_SWITCH
16	RESTAURANT	VISIT_UPDATE	restaurant changes visit state	CUSTOMER, RESTAURANT	refresh visit state		merged visit close/delete updates
17	RESTAURANT	WAITING_QUEUE_UPDATE	restaurant changes queue state	CUSTOMER, RESTAURANT	refresh waiting state		
18	RESTAURANT	EMPLOYEE_UPDATE	restaurant changes employee data	RESTAURANT	refresh employee data		
19	RESTAURANT	EMPLOYEE_DEACTIVATE	restaurant deactivates employee	RESTAURANT	show message and logout affected employee		
20	RESTAURANT	PRINTER_UPDATE	restaurant changes printer settings	RESTAURANT	refresh printer settings		
21	SAT	LICENSE_UPDATE	SAT changes license	RESTAURANT	update license data		
22	SAT	LICENSE_DEACTIVATE	SAT deactivates license	RESTAURANT, SAT	show deactivation and logout		
23	SAT	CUSTOMER_UPDATE	SAT changes customer data	CUSTOMER, SAT	refresh customer data		
24	SAT	CUSTOMER_DEACTIVATE	SAT deactivates customer	CUSTOMER, SAT	show deactivation and logout		
25	SAT	EMPLOYEE_UPDATE	SAT changes employee data	RESTAURANT, KITCHEN_TOOL, SAT	refresh employee data		merged create/update employee
26	SAT	EMPLOYEE_DEACTIVATE	SAT deactivates employee	RESTAURANT, KITCHEN_TOOL, SAT	show deactivation and logout affected employee		
27	SAT	KITCHEN_UPDATE	SAT changes kitchen data	RESTAURANT, KITCHEN_TOOL, SAT	refresh kitchen state		merged create/update kitchen
28	SAT	KITCHEN_DEACTIVATE	SAT deactivates kitchen	RESTAURANT, KITCHEN_TOOL, SAT	show deactivation and logout where required		
29	SAT	LANGUAGE_UPDATE	SAT updates language for applications	RESTAURANT, KITCHEN_TOOL, CUSTOMER	refresh translations		
30	SAT	RESTAURANT_UPDATE	SAT changes restaurant data	RESTAURANT, KITCHEN_TOOL, SAT	refresh restaurant state		merged update/reactivate restaurant
31	SAT	RESTAURANT_DEACTIVATE	SAT deactivates restaurant	RESTAURANT, KITCHEN_TOOL, SAT	show message and logout		
32	SAT	REWARD_UPDATE	SAT changes reward	CUSTOMER	refresh reward data		
33	SAT	PAYMENT_UPDATE	SAT changes payment settings	CUSTOMER, RESTAURANT, SAT	refresh payment configuration		merged customer + restaurant payment updates
34	SAT	KITCHEN_MODULE_UPDATE	SAT changes global kitchen module status	RESTAURANT, KITCHEN_TOOL, SAT	refresh global kitchen module state		
35	RESTAURANT	EVENT_PING	lab ping to verify target listener runtime	RESTAURANT, KITCHEN_TOOL, CUSTOMER, SAT	show ping dialog or trace target listener activity		debug verification event
36	RESTAURANT	PRINT_JOB	lab trigger to verify shared printer job execution	RESTAURANT, KITCHEN_TOOL, CUSTOMER, SAT	refresh printer queue and execute pending print jobs where supported		debug verification event
''';
