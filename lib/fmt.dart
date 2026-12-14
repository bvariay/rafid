import 'package:intl/intl.dart';

import 'app_state.dart';

final _num = NumberFormat('#,##0.##', 'en');

String money(num v) => '${_num.format(v)} ${AppState.currency.value}';
String qtyText(num v) => _num.format(v);
