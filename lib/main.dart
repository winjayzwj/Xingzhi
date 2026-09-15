import 'package:flutter/material.dart';

import 'app/app_state.dart';
import 'app/xingzhi_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(XingzhiApp(state: AppState()));
}
