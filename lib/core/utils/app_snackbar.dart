import 'package:flutter/material.dart';

class AppSnackbar{

  static void show(
      BuildContext context,
      String message,
      {bool error=false}){

    ScaffoldMessenger.of(context).showSnackBar(

      SnackBar(

        backgroundColor:
            error ? Colors.red : Colors.green,

        content: Text(message),

      ),

    );

  }

}