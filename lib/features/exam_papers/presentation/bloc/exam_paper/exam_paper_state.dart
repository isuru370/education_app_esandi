part of 'exam_paper_bloc.dart';

sealed class ExamPaperState extends Equatable {
  const ExamPaperState();
  
  @override
  List<Object> get props => [];
}

final class ExamPaperInitial extends ExamPaperState {}
