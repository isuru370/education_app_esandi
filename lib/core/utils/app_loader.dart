import 'package:flutter/material.dart';

class AppLoader{

  static void show(BuildContext context){

    showDialog(

      context: context,

      barrierDismissible: false,

      builder: (_){

        return const Center(

          child: CircularProgressIndicator(),

        );

      },

    );

  }

  static void hide(BuildContext context){

    Navigator.pop(context);

  }

}