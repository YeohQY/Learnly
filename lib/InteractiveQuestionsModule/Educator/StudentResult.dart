import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class StudentResultPage extends StatefulWidget {
  final Map<String, dynamic> studentData;
  final List<Map<String, dynamic>> attempts;
  final List<Map<String, dynamic>> questions;
  final String quizTitle;

  const StudentResultPage({
    super.key,
    required this.studentData,
    required this.attempts,
    required this.questions,
    required this.quizTitle,
  });

  @override
  State<StudentResultPage> createState() => _StudentResultPageState();
}

class _StudentResultPageState extends State<StudentResultPage> {
  int? _selectedAttemptIndex;

  @override
  Widget build(BuildContext context) {
    final studentName = widget.studentData['userName'] ?? 'Unknown Student';
    final studentImage = widget.studentData['userPicture'] ?? '';

    // Calculate statistics
    double bestScore = 0;
    double totalScore = 0;
    for (var attempt in widget.attempts) {
      final score = attempt['score'] ?? 0.0;
      totalScore += score;
      if (score > bestScore) bestScore = score;
    }
    double averageScore = totalScore / widget.attempts.length;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          'Student Result Details',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Student Info Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  spreadRadius: 1,
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 35,
                      backgroundColor: _getScoreColor(bestScore).withOpacity(0.1),
                      backgroundImage: studentImage.isNotEmpty
                          ? MemoryImage(base64Decode(studentImage))
                          : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            studentName,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.quizTitle,
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Statistics Cards
                Row(
                  children: [
                    const SizedBox(width: 12),
                    _buildStatCard(
                      icon: Icons.edit_note,
                      label: 'Attempts \n',
                      value: '${widget.attempts.length}',
                      color: Colors.blue,
                    ),
                    const SizedBox(width: 12),
                    _buildStatCard(
                      icon: Icons.emoji_events,
                      label: 'Best Score \n',
                      value: '${bestScore.toStringAsFixed(1)}%',
                      color: Colors.green,
                    ),
                    const SizedBox(width: 12),
                    _buildStatCard(
                      icon: averageScore == 0
                          ? Icons.remove
                          : averageScore == 50
                          ? Icons.trending_flat
                          : averageScore > 50
                          ? Icons.trending_up
                          : Icons.trending_down,
                      label: 'Average Score',
                      value: '${averageScore.toStringAsFixed(1)}%',
                      color: Colors.orange,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Content Area
          Expanded(
            child: _selectedAttemptIndex == null
                ? _buildAttemptsList()
                : _buildAttemptDetails(),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: color,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttemptsList() {

    final reversedAttempts = widget.attempts.reversed.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Quiz Attempts Record:',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: reversedAttempts.length,
            itemBuilder: (context, index) {
              final attempt = reversedAttempts[index];
              final originalIndex = widget.attempts.length - 1 - index;
              final score = attempt['score'] ?? 0.0;
              final pointsEarned = attempt['pointsEarned'] ?? 0;
              final timestamp = attempt['timestamp'] as Timestamp?;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      spreadRadius: 1,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      setState(() {
                        _selectedAttemptIndex = originalIndex;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: _getScoreColor(score).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(25),
                            ),
                            child: Center(
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: _getScoreColor(score),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 16),

                          // Attempt Info
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.star, size: 16, color: Colors.amber[600]),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Score: ${score.toStringAsFixed(1)}%',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(Icons.emoji_events, size: 14, color: Colors.orange[600]),
                                    const SizedBox(width: 4),
                                    Text(
                                      '$pointsEarned points earned',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                                if (timestamp != null) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.calendar_today, size: 14, color: Colors.grey[500]),
                                      const SizedBox(width: 4),
                                      Text(
                                        _formatDate(timestamp.toDate()),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[500],
                                        ),
                                      ),

                                      SizedBox(width: 9,),

                                      Icon(Icons.access_time, size: 14, color: Colors.grey[500]),
                                      const SizedBox(width: 4),
                                      Text(
                                        _formatTime(timestamp.toDate()),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[500],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // Score Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _getScoreColor(score),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${score.toStringAsFixed(0)}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),

                          const SizedBox(width: 8),

                          // Arrow Icon
                          Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                            color: Colors.grey[400],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAttemptDetails() {
    final attempt = widget.attempts[_selectedAttemptIndex!];
    final score = attempt['score'] ?? 0.0;
    final answers = attempt['answers'];

    return Column(
      children: [
        // Header with Back Button
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _selectedAttemptIndex = null;
                  });
                },
                icon: const Icon(Icons.arrow_back),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.grey[100],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Attempt ${widget.attempts.length - _selectedAttemptIndex!} Details',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Score: ${score.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 14,
                        color: _getScoreColor(score),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Questions and Answers
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: widget.questions.length,
            itemBuilder: (context, questionIndex) {
              final question = widget.questions[questionIndex];
              final questionText = question['questionText'] ?? '';
              final options = List<String>.from(question['options'] ?? []);

              // Get correct answers
              final correctAnswerIndices = question['correctAnswerIndices'] != null
                  ? Set<int>.from(question['correctAnswerIndices'])
                  : {question['correctAnswerIndex'] ?? 0};

              // Get user answers
              Set<int> userAnswers = {};
              if (answers != null) {
                if (answers is Map && answers.containsKey('question_$questionIndex')) {
                  userAnswers = Set<int>.from(answers['question_$questionIndex'] ?? []);
                } else if (answers is List && questionIndex < answers.length) {
                  if (answers[questionIndex] is List) {
                    userAnswers = Set<int>.from(answers[questionIndex]);
                  } else if (answers[questionIndex] is int) {
                    userAnswers = {answers[questionIndex]};
                  }
                }
              }

              // Check if answer is correct
              final isCorrect = userAnswers.length == correctAnswerIndices.length &&
                  userAnswers.every((answer) => correctAnswerIndices.contains(answer));

              return Container(
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isCorrect ? Colors.green[300]! : Colors.red[300]!,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      spreadRadius: 1,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Question Header
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isCorrect ? Colors.green[600] : Colors.red[600],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Q${questionIndex + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Icon(
                            isCorrect ? Icons.check_circle : Icons.cancel,
                            color: isCorrect ? Colors.green[600] : Colors.red[600],
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isCorrect ? 'Correct' : 'Incorrect',
                            style: TextStyle(
                              color: isCorrect ? Colors.green[600] : Colors.red[600],
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Question Text
                      Text(
                        questionText,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),

                      const SizedBox(height: 16),

                      ...options.asMap().entries.map((entry) {
                        final optionIndex = entry.key;
                        final optionText = entry.value;
                        final optionLabel = String.fromCharCode(65 + optionIndex);

                        final isUserAnswer = userAnswers.contains(optionIndex);
                        final isCorrectAnswer = correctAnswerIndices.contains(optionIndex);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isUserAnswer || isCorrectAnswer
                                ? (isCorrectAnswer ? Colors.green[50] : Colors.red[50])
                                : Colors.grey[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isUserAnswer || isCorrectAnswer
                                  ? (isCorrectAnswer ? Colors.green[300]! : Colors.red[300]!)
                                  : Colors.grey[300]!,
                              width: 2,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: isUserAnswer || isCorrectAnswer
                                      ? (isCorrectAnswer ? Colors.green[300]! : Colors.red[300]!)
                                      : Colors.grey[300]!,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Center(
                                  child: Text(
                                    optionLabel,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  optionText,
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
                                    '(Student answer)',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey,
                                      fontWeight: FontWeight.bold,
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
                      }).toList(),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 90) return Colors.green[600]!;
    if (score >= 80) return Colors.blue[600]!;
    if (score >= 70) return Colors.orange[600]!;
    if (score >= 60) return Colors.amber[700]!;
    return Colors.red[600]!;
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }
}