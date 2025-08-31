import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:learnly/InteractiveQuestionsModule/Student/TakeQuiz.dart';
import 'package:learnly/InteractiveQuestionsModule/Student/Leaderboard.dart';

import 'EducatorPostedQuizList.dart';

class QuizDetailPage extends StatefulWidget {
  final Map<String, dynamic> quizData;
  final Map<String, dynamic> educatorData;

  const QuizDetailPage({
    super.key,
    required this.quizData,
    required this.educatorData,
  });

  @override
  State<QuizDetailPage> createState() => _QuizDetailPageState();
}

class _QuizDetailPageState extends State<QuizDetailPage> {
  late Stream<DocumentSnapshot> _quizStream;

  @override
  void initState() {
    super.initState();
    _quizStream = FirebaseFirestore.instance
        .collection('quiz')
        .doc(widget.quizData['subject'])
        .collection('quizzes')
        .doc(widget.quizData['documentId'])
        .snapshots();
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

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _quizStream,
      builder: (context, snapshot) {
        // Use real-time data if available, otherwise fall back to initial data
        Map<String, dynamic> currentQuizData = widget.quizData;

        if (snapshot.hasData && snapshot.data!.exists) {
          currentQuizData = snapshot.data!.data() as Map<String, dynamic>;
          currentQuizData['subject'] = widget.quizData['subject'];
          currentQuizData['documentId'] = widget.quizData['documentId'];
        }

        final quizTitle = currentQuizData['quizTitle'] ?? 'Untitled Quiz';
        final questionCount = currentQuizData['questionCount'] ?? 0;
        final subject = currentQuizData['subject'] ?? 'Unknown';
        final educatorName = widget.educatorData['userName'] ?? 'Unknown Educator';
        final educatorQualification = widget.educatorData['qualification'] ?? 'Unknown Qualification';
        final educatorQualificationImage = widget.educatorData['qualificationDocument' ?? 'Unknown QualificationImage'];
        final educatorImage = widget.educatorData['userPicture'] ?? '';
        final createdTime = currentQuizData['createdTime'] as Timestamp?;
        final totalAttempts = currentQuizData['totalAttempts'] ?? 0; // This will update in real-time
        final lastUpdateTime = currentQuizData['lastUpdateTime'] as Timestamp?;
        final quizId = currentQuizData['documentId'] ?? '';
        final quizChapter = currentQuizData['quizChapter'] ?? 'N/A';
        final quizLevel = currentQuizData['quizLevel'] ?? 0;

        Color _getLevelColor(int level) {
          switch (level) {
            case 1:
              return Colors.green;
            case 2:
              return Colors.blue;
            case 3:
              return Colors.purple;
            case 4:
              return Colors.orange;
            case 5:
              return Colors.red;
            default:
              return Colors.grey;
          }
        }

        final Map<String, Color> _subjectColors = {
          'BM': Colors.purple,
          'BI': Colors.blue,
          'Math': Colors.orange,
          'SJ': Colors.green,
          'SC': Colors.red,
        };

        final Map<String, String> subjectDisplayNames = {
          'BM': 'Bahasa Melayu',
          'BI': 'English',
          'Math': 'Mathematics',
          'SJ': 'Sejarah',
          'SC': 'Science',
        };

        return Scaffold(
          backgroundColor: Colors.grey[50],
          body: CustomScrollView(
            slivers: [
              // Custom App Bar with gradient
              SliverAppBar(
                expandedHeight: 120,
                floating: false,
                pinned: true,
                backgroundColor: Colors.blue,
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 12),
                            Text(
                              'Quiz Title: $quizTitle',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                actions: [
                  IconButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => LeaderboardPage(
                            quizId: quizId,
                            subject: subject,
                            quizTitle: quizTitle,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.leaderboard_outlined, color: Colors.white, size: 25,),
                    tooltip: 'Leaderboard',
                  ),
                ],
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatCard(
                              icon: Icons.quiz,
                              title: 'Total Questions',
                              value: '$questionCount',
                              color: Colors.blue,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatCard(
                              icon: Icons.people,
                              title: 'Total Attempts',
                              value: '$totalAttempts', // Real-time updated value
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Educator Information
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Posted by',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                // Make the CircleAvatar clickable
                                InkWell(
                                  onTap: () {
                                    // Get the educatorID from the quiz data
                                    final educatorId = currentQuizData['educatorID'] ?? '';
                                    print('Educator ID: $educatorId'); // Debug print

                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => EducatorQuizListPage(
                                          educatorId: educatorId,
                                          educatorName: educatorName,
                                          educatorImage: educatorImage,
                                          educatorQualification: educatorQualification,
                                          educatorQualificationImgae: educatorQualificationImage,
                                        ),
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(30),
                                  child: CircleAvatar(
                                    radius: 30,
                                    backgroundColor: Colors.blue.withOpacity(0.1),
                                    backgroundImage: educatorImage.isNotEmpty
                                        ? MemoryImage(base64Decode(educatorImage))
                                        : null,
                                    child: educatorImage.isEmpty
                                        ? Icon(
                                      Icons.person,
                                      color: Colors.blue,
                                      size: 32,
                                    )
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: InkWell(
                                    onTap: () {
                                      // Get the educatorID from the quiz data
                                      final educatorId = currentQuizData['educatorID'] ?? '';
                                      print('Educator ID: $educatorId'); // Debug print

                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => EducatorQuizListPage(
                                            educatorId: educatorId,
                                            educatorName: educatorName,
                                            educatorImage: educatorImage,
                                            educatorQualification: educatorQualification,
                                            educatorQualificationImgae: educatorQualificationImage,
                                          ),
                                        ),
                                      );
                                    },
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          educatorName,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black87,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          educatorQualification,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey[600],
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Quiz Information
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Quiz Information',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 16),

                            _buildInfoRow(
                              icon: Icons.book,
                              label: 'Subject',
                              value: subjectDisplayNames[subject] ?? subject,
                              valueColor: _subjectColors[subject],
                            ),
                            const SizedBox(height: 12),

                            _buildInfoRow(
                              icon: Icons.folder,
                              label: 'Chapter',
                              value: quizChapter.toString(),
                            ),
                            const SizedBox(height: 12),

                            _buildInfoRow(
                              icon: Icons.signal_cellular_alt,
                              label: 'Level',
                              value: quizLevel.toString(),
                              valueColor: _getLevelColor(quizLevel),
                            ),
                            const SizedBox(height: 12),

                            if (createdTime != null)
                              _buildInfoRow(
                                icon: Icons.calendar_today,
                                label: 'Posted At',
                                value: '${_formatDate(createdTime.toDate())} — ${_formatTime(createdTime.toDate())}',
                              ),

                            if (createdTime != null) const SizedBox(height: 12),

                            if (lastUpdateTime != null)
                              _buildInfoRow(
                                icon: Icons.update,
                                label: 'Last Updated',
                                value: '${_formatDate(lastUpdateTime.toDate())} — ${_formatTime(lastUpdateTime.toDate())}',
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 40),

                      // Start Quiz Button
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: () {
                            if (quizId.isNotEmpty && subject.isNotEmpty) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => TakeQuizPage(
                                    quizId: quizId,
                                    subject: subject,
                                  ),
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Invalid quiz data')),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            elevation: 4,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                          ),
                          child: const Text(
                            'Start Quiz',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: color,
              size: 24,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: Colors.grey[600],
        ),
        const SizedBox(width: 12),
        Text(
          '$label:',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14,
              color: valueColor ?? Colors.black87,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}