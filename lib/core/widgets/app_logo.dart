import 'package:flutter/material.dart';

import '../constants/app_assets.dart';

class AppLogo extends StatelessWidget {

  const AppLogo({super.key,this.size=150});

  final double size;

  @override
  Widget build(BuildContext context) {

    return Image.asset(

      AppAssets.logo,

      width: size,

      height: size,

    );

  }

}