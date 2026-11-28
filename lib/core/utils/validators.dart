class Validators {

  static String? email(String? value){

    if(value==null || value.isEmpty){

      return "Email is required";

    }

    final regex = RegExp(r'^[^@]+@[^@]+\.[^@]+');

    if(!regex.hasMatch(value)){

      return "Invalid Email";

    }

    return null;

  }

  static String? password(String? value){

    if(value==null || value.isEmpty){

      return "Password is required";

    }

    if(value.length<6){

      return "Minimum 6 characters";

    }

    return null;

  }

}