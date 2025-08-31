import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'TakeQuiz.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:url_launcher/url_launcher.dart';

class MyResultPage extends StatefulWidget {
  final List<QuizQuestion> questions;
  final List<Set<int>> selectedAnswers;
  final double percentageCorrect;
  final int pointsEarned;
  final String quizTitle;
  final String studentName;
  final String studentEmail;

  const MyResultPage({
    super.key,
    required this.questions,
    required this.selectedAnswers,
    required this.percentageCorrect,
    required this.pointsEarned,
    required this.quizTitle,
    required this.studentName,
    required this.studentEmail,
  });

  @override
  State<MyResultPage> createState() => _MyResultPageState();
}

class _MyResultPageState extends State<MyResultPage> {
  bool _isGeneratingPdf = false;
  bool _isDownloading = false;

  Color _getScoreColor(double percentage) {
    if (percentage >= 70) return Colors.green;
    if (percentage >= 50) return Colors.orange;
    return Colors.red;
  }

  String _getGradeText(double percentage) {
    if (percentage >= 100) return 'Perfect!';
    if (percentage >= 70) return 'Excellent';
    if (percentage >= 50) return 'Good Job!';
    return 'Keep Trying!';
  }

  bool _isCorrectAnswer(int questionIndex) {
    final userAnswers = widget.selectedAnswers[questionIndex];
    final correctAnswers = widget.questions[questionIndex].correctAnswerIndices;
    return userAnswers.length == correctAnswers.length &&
        userAnswers.every((answer) => correctAnswers.contains(answer));
  }

  Future<void> _downloadPdf() async {
    // Request storage permission
    final status = await Permission.storage.request();
    if (!status.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Storage permission denied')),
        );
      }
      return;
    }

    setState(() => _isDownloading = true);

    try {
      final pdf = pw.Document();
      final now = DateTime.now();
      final formattedDate = DateFormat('dd MMMM yyyy - hh:mm a').format(now);

      // Calculate correct answers count
      int correctCount = 0;
      for (int i = 0; i < widget.questions.length; i++) {
        if (_isCorrectAnswer(i)) correctCount++;
      }

      // Generate PDF (same as your existing PDF generation code)
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) {
            return [
              // Header
              pw.Container(
                padding: const pw.EdgeInsets.all(20),
                decoration: pw.BoxDecoration(
                  color: PdfColors.blue50,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Quiz Result Report',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue900,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      'Quiz Title: ${widget.quizTitle}',
                      style: pw.TextStyle(
                        fontSize: 18,
                        color: PdfColors.blue800,
                      ),
                    ),
                    pw.SizedBox(height: 16),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('Student: ${widget.studentName}'),
                            pw.Text('Email: ${widget.studentEmail}'),
                          ],
                        ),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Text('Date Taken:', style: pw.TextStyle(fontSize: 12, color: PdfColors.grey600)),
                            pw.Text(formattedDate),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 20),

              // Score Summary
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                  children: [
                    pw.Column(
                      children: [
                        pw.Text(
                          '${widget.percentageCorrect.toStringAsFixed(1)}%',
                          style: pw.TextStyle(
                            fontSize: 28,
                            fontWeight: pw.FontWeight.bold,
                            color: widget.percentageCorrect >= 70
                                ? PdfColors.green
                                : widget.percentageCorrect >= 50
                                ? PdfColors.orange
                                : PdfColors.red,
                          ),
                        ),
                        pw.Text('Overall Score'),
                      ],
                    ),
                    pw.Column(
                      children: [
                        pw.Text(
                          '$correctCount / ${widget.questions.length}',
                          style: pw.TextStyle(
                            fontSize: 24,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text('Questions Correct'),
                      ],
                    ),
                    pw.Column(
                      children: [
                        pw.Text(
                          '${widget.pointsEarned} / 100',
                          style: pw.TextStyle(
                            fontSize: 24,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.blue,
                          ),
                        ),
                        pw.Text('Points Earned'),
                      ],
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 20),

              // Questions and Answers
              pw.Text(
                'Detailed Answers',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 10),

              ...List.generate(widget.questions.length, (index) {
                final question = widget.questions[index];
                final userAnswers = widget.selectedAnswers[index];
                final isCorrect = _isCorrectAnswer(index);

                return pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 16),
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(
                      color: isCorrect ? PdfColors.green300 : PdfColors.red300,
                    ),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        children: [
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: pw.BoxDecoration(
                              color: isCorrect ? PdfColors.green100 : PdfColors.red100,
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                            child: pw.Text(
                              'Question ${index + 1}',
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                            ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Text(
                            isCorrect ? 'Correct' : 'Incorrect',
                            style: pw.TextStyle(
                              color: isCorrect ? PdfColors.green : PdfColors.red,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        question.questionText,
                        style: const pw.TextStyle(fontSize: 14),
                      ),
                      pw.SizedBox(height: 8),

                      // Options
                      ...List.generate(question.options.length, (optIndex) {
                        final isUserAnswer = userAnswers.contains(optIndex);
                        final isCorrectAnswer = question.correctAnswerIndices.contains(optIndex);

                        return pw.Container(
                          margin: const pw.EdgeInsets.only(bottom: 4),
                          padding: const pw.EdgeInsets.all(8),
                          decoration: pw.BoxDecoration(
                            color: isUserAnswer
                                ? (isCorrectAnswer ? PdfColors.green50 : PdfColors.red50)
                                : (isCorrectAnswer ? PdfColors.green50 : PdfColors.white),
                            border: pw.Border.all(
                              color: isUserAnswer
                                  ? (isCorrectAnswer ? PdfColors.green : PdfColors.red)
                                  : (isCorrectAnswer ? PdfColors.green : PdfColors.grey300),
                            ),
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Row(
                            children: [
                              pw.Container(
                                width: 20,
                                height: 20,
                                margin: const pw.EdgeInsets.only(right: 8),
                                decoration: pw.BoxDecoration(
                                  shape: pw.BoxShape.circle,
                                  color: isUserAnswer
                                      ? (isCorrectAnswer ? PdfColors.green : PdfColors.red)
                                      : PdfColors.grey300,
                                ),
                                child: pw.Center(
                                  child: pw.Text(
                                    String.fromCharCode(65 + optIndex),
                                    style: pw.TextStyle(
                                      color: PdfColors.white,
                                      fontSize: 12,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              pw.Expanded(
                                child: pw.Text(
                                  question.options[optIndex],
                                  style: pw.TextStyle(
                                    fontSize: 12,
                                    color: isUserAnswer && !isCorrectAnswer
                                        ? PdfColors.red700
                                        : PdfColors.black,
                                  ),
                                ),
                              ),
                              if (isUserAnswer)
                                pw.Text(
                                  ' (Your answer)',
                                  style: pw.TextStyle(
                                    fontSize: 10,
                                    color: PdfColors.grey600,
                                  ),
                                ),
                              if (isCorrectAnswer && !isUserAnswer)
                                pw.Text(
                                  ' (Correct answer)',
                                  style: pw.TextStyle(
                                    fontSize: 10,
                                    color: PdfColors.green,
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),

                      if (!isCorrect) ...[
                        pw.SizedBox(height: 8),
                        pw.Container(
                          padding: const pw.EdgeInsets.all(8),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.blue50,
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                'Answer Explanation:',
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              pw.SizedBox(height: 4),
                              pw.Text(
                                question.explanation,
                                style: const pw.TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ];
          },
        ),
      );

      final fileName = 'quiz_result_${DateFormat('yyyyMMdd_HHmmss').format(now)}.pdf';

      // Get downloads directory
      Directory? downloadsDir;
      if (Platform.isAndroid) {
        downloadsDir = Directory('/storage/emulated/0/Download');
      } else {
        downloadsDir = await getApplicationDocumentsDirectory();
      }

      // Create file path
      final filePath = '${downloadsDir.path}/$fileName';
      final file = File(filePath);

      // Write PDF file
      final pdfBytes = await pdf.save();
      await file.writeAsBytes(pdfBytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF download successful'),
            duration: const Duration(seconds: 5),
          ),
        );
      }

    } catch (e) {
      print('Error downloading PDF: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: ${e.toString()}')),
        );
      }
    } finally {
      setState(() => _isDownloading = false);
    }
  }

  Future<void> _generateAndSharePdf() async {
    setState(() => _isGeneratingPdf = true);

    try {
      final pdf = pw.Document();
      final now = DateTime.now();
      final formattedDate = DateFormat('dd MMMM yyyy - hh:mm a').format(now);

      // Calculate correct answers count
      int correctCount = 0;
      for (int i = 0; i < widget.questions.length; i++) {
        if (_isCorrectAnswer(i)) correctCount++;
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) {
            return [
              // Header
              pw.Container(
                padding: const pw.EdgeInsets.all(20),
                decoration: pw.BoxDecoration(
                  color: PdfColors.blue50,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Quiz Result Report',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue900,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      'Quiz Title: ${widget.quizTitle}',
                      style: pw.TextStyle(
                        fontSize: 18,
                        color: PdfColors.blue800,
                      ),
                    ),
                    pw.SizedBox(height: 16),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('Student Name: ${widget.studentName}'),
                            pw.Text('Email: ${widget.studentEmail}'),
                          ],
                        ),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Text('Date Taken:', style: pw.TextStyle(fontSize: 12, color: PdfColors.grey600)),
                            pw.Text(formattedDate),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 20),

              // Score Summary
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                  children: [
                    pw.Column(
                      children: [
                        pw.Text(
                          '${widget.percentageCorrect.toStringAsFixed(1)}%',
                          style: pw.TextStyle(
                            fontSize: 28,
                            fontWeight: pw.FontWeight.bold,
                            color: widget.percentageCorrect >= 70
                                ? PdfColors.green
                                : widget.percentageCorrect >= 50
                                ? PdfColors.orange
                                : PdfColors.red,
                          ),
                        ),
                        pw.Text('Overall Score'),
                      ],
                    ),
                    pw.Column(
                      children: [
                        pw.Text(
                          '$correctCount / ${widget.questions.length}',
                          style: pw.TextStyle(
                            fontSize: 24,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text('Questions Correct'),
                      ],
                    ),
                    pw.Column(
                      children: [
                        pw.Text(
                          '${widget.pointsEarned} / 100',
                          style: pw.TextStyle(
                            fontSize: 24,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.blue,
                          ),
                        ),
                        pw.Text('Points Earned'),
                      ],
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 20),

              // Questions and Answers
              pw.Text(
                'Detailed Answers',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 10),

              ...List.generate(widget.questions.length, (index) {
                final question = widget.questions[index];
                final userAnswers = widget.selectedAnswers[index];
                final isCorrect = _isCorrectAnswer(index);

                return pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 16),
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(
                      color: isCorrect ? PdfColors.green300 : PdfColors.red300,
                    ),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        children: [
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: pw.BoxDecoration(
                              color: isCorrect ? PdfColors.green100 : PdfColors.red100,
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                            child: pw.Text(
                              'Question ${index + 1}',
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                            ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Text(
                            isCorrect ? 'Correct' : 'Incorrect',
                            style: pw.TextStyle(
                              color: isCorrect ? PdfColors.green : PdfColors.red,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        question.questionText,
                        style: const pw.TextStyle(fontSize: 14),
                      ),
                      pw.SizedBox(height: 8),

                      // Options
                      ...List.generate(question.options.length, (optIndex) {
                        final isUserAnswer = userAnswers.contains(optIndex);
                        final isCorrectAnswer = question.correctAnswerIndices.contains(optIndex);

                        return pw.Container(
                          margin: const pw.EdgeInsets.only(bottom: 4),
                          padding: const pw.EdgeInsets.all(8),
                          decoration: pw.BoxDecoration(
                            color: isUserAnswer
                                ? (isCorrectAnswer ? PdfColors.green50 : PdfColors.red50)
                                : (isCorrectAnswer ? PdfColors.green50 : PdfColors.white),
                            border: pw.Border.all(
                              color: isUserAnswer
                                  ? (isCorrectAnswer ? PdfColors.green : PdfColors.red)
                                  : (isCorrectAnswer ? PdfColors.green : PdfColors.grey300),
                            ),
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Row(
                            children: [
                              pw.Container(
                                width: 20,
                                height: 20,
                                margin: const pw.EdgeInsets.only(right: 8),
                                decoration: pw.BoxDecoration(
                                  shape: pw.BoxShape.circle,
                                  color: isUserAnswer
                                      ? (isCorrectAnswer ? PdfColors.green : PdfColors.red)
                                      : PdfColors.grey300,
                                ),
                                child: pw.Center(
                                  child: pw.Text(
                                    String.fromCharCode(65 + optIndex),
                                    style: pw.TextStyle(
                                      color: PdfColors.white,
                                      fontSize: 12,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              pw.Expanded(
                                child: pw.Text(
                                  question.options[optIndex],
                                  style: pw.TextStyle(
                                    fontSize: 12,
                                    color: isUserAnswer && !isCorrectAnswer
                                        ? PdfColors.red700
                                        : PdfColors.black,
                                  ),
                                ),
                              ),
                              if (isUserAnswer)
                                pw.Text(
                                  ' (Your answer)',
                                  style: pw.TextStyle(
                                    fontSize: 10,
                                    color: PdfColors.grey600,
                                  ),
                                ),
                              if (isCorrectAnswer && !isUserAnswer)
                                pw.Text(
                                  ' (Correct answer)',
                                  style: pw.TextStyle(
                                    fontSize: 10,
                                    color: PdfColors.green,
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),

                      if (!isCorrect) ...[
                        pw.SizedBox(height: 8),
                        pw.Container(
                          padding: const pw.EdgeInsets.all(8),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.blue50,
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                'Answer Explanation:',
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              pw.SizedBox(height: 4),
                              pw.Text(
                                question.explanation,
                                style: const pw.TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ];
          },
        ),
      );

      // Save and share the PDF
      await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'quiz_result_${DateFormat('yyyyMMdd_HHmmss').format(now)}.pdf',
      );

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error generating PDF: $e')),
      );
    } finally {
      setState(() => _isGeneratingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scoreColor = _getScoreColor(widget.percentageCorrect);
    final gradeText = _getGradeText(widget.percentageCorrect);
    int correctCount = 0;

    for (int i = 0; i < widget.questions.length; i++) {
      if (_isCorrectAnswer(i)) correctCount++;
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'My Result',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _isDownloading ? null : _downloadPdf,
            icon: _isDownloading
                ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
                : const Icon(Icons.download, color: Colors.white),
            tooltip: 'Download PDF',
          ),

          IconButton(
            onPressed: _isGeneratingPdf ? null : _generateAndSharePdf,
            icon: _isGeneratingPdf
                ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
                : const Icon(Icons.share, color: Colors.white),
            tooltip: 'Share Result',
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Score Summary Card
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    spreadRadius: 1,
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Text(
                    widget.quizTitle,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),

                  // Score Circle
                  Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          scoreColor.withOpacity(0.2),
                          scoreColor.withOpacity(0.1),
                        ],
                      ),
                      border: Border.all(
                        color: scoreColor,
                        width: 4,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${widget.percentageCorrect.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                            color: scoreColor,
                          ),
                        ),
                        Text(
                          gradeText,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: scoreColor,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Stats Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildStatItem(
                        icon: Icons.check_circle,
                        value: '$correctCount',
                        label: 'Correct',
                        color: Colors.green,
                      ),
                      _buildStatItem(
                        icon: Icons.cancel,
                        value: '${widget.questions.length - correctCount}',
                        label: 'Wrong',
                        color: Colors.red,
                      ),
                      _buildStatItem(
                        icon: Icons.emoji_events,
                        value: '${widget.pointsEarned}',
                        label: 'Points Earned',
                        color: Colors.orange,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Questions Review
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Question Review',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${widget.questions.length} Questions',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Questions List
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: widget.questions.length,
              itemBuilder: (context, index) {
                final question = widget.questions[index];
                final userAnswers = widget.selectedAnswers[index];
                final isCorrect = _isCorrectAnswer(index);

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isCorrect ? Colors.green.withOpacity(0.3) : Colors.red.withOpacity(0.3),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.05),
                        spreadRadius: 1,
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Question Header
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isCorrect
                              ? Colors.green.withOpacity(0.1)
                              : Colors.red.withOpacity(0.1),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(14),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: isCorrect ? Colors.green : Colors.red,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Q${index + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                question.questionText,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                            Icon(
                              isCorrect ? Icons.check_circle : Icons.cancel,
                              color: isCorrect ? Colors.green : Colors.red,
                              size: 24,
                            ),
                          ],
                        ),
                      ),

                      // Options
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: List.generate(question.options.length, (optIndex) {
                            final isUserAnswer = userAnswers.contains(optIndex);
                            final isCorrectAnswer = question.correctAnswerIndices.contains(optIndex);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isUserAnswer
                                    ? (isCorrectAnswer ? Colors.green[50] : Colors.red[50])
                                    : (isCorrectAnswer ? Colors.green[50] : Colors.grey[50]),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isUserAnswer
                                      ? (isCorrectAnswer ? Colors.green : Colors.red)
                                      : (isCorrectAnswer ? Colors.green : Colors.grey[300]!),
                                  width: isUserAnswer || isCorrectAnswer ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isUserAnswer
                                          ? (isCorrectAnswer ? Colors.green : Colors.red)
                                          : (isCorrectAnswer ? Colors.green : Colors.grey[300]),
                                    ),
                                    child: Center(
                                      child: Text(
                                        String.fromCharCode(65 + optIndex),
                                        style: TextStyle(
                                          color: isUserAnswer || isCorrectAnswer
                                              ? Colors.white
                                              : Colors.grey[600],
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      question.options[optIndex],
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: isUserAnswer || isCorrectAnswer
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                        color: isUserAnswer && !isCorrectAnswer
                                            ? Colors.red[700]
                                            : Colors.black87,
                                      ),
                                    ),
                                  ),
                                  if (isUserAnswer)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 4),
                                      child: Text(
                                        '(Your answer) ',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isCorrectAnswer ? Colors.grey : Colors.grey,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  if (isUserAnswer && isCorrectAnswer)
                                    const Icon(Icons.check, color: Colors.green, size: 20),
                                  if (isUserAnswer && !isCorrectAnswer)
                                    const Icon(Icons.close, color: Colors.red, size: 20),
                                  if (!isUserAnswer && isCorrectAnswer)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.green,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Text(
                                        'Correct Answer',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ),

                      // Explanation (shown for wrong answers)
                      if (!isCorrect && question.explanation.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue[200]!),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.info_outline, color: Colors.blue[700], size: 16),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Answer Explanation',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue[700],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                question.explanation,
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: color,
            size: 24,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }
}

// Remove the QuizQuestion class definition from here since we're importing it