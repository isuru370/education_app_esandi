import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

part 'exam_paper_event.dart';
part 'exam_paper_state.dart';

class ExamPaperBloc extends Bloc<ExamPaperEvent, ExamPaperState> {
  ExamPaperBloc() : super(ExamPaperInitial()) {
    on<ExamPaperEvent>((event, emit) {
      // TODO: implement event handler
    });
  }
}
