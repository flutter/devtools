// Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:custom_widgets/custom_widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  runApp(
    const CustomApp(
      home: HomeScreen(),
    ),
  );
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomContainer(
      color: Colors.cyanAccent,
      child: CustomCenter(
        child: CustomButton(
          onPressed: () {},
          child: const CustomText(
            'Click Me!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
