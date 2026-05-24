import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'EditQuiz.dart';

class ViewMyEditQuiz extends StatefulWidget {
  const ViewMyEditQuiz({super.key});

  @override
  State<ViewMyEditQuiz> createState() => _ViewMyEditQuizState();
}

class _ViewMyEditQuizState extends State<ViewMyEditQuiz> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Filter variables
  String _selectedSubject = 'All';
  int _selectedLevel = 0; // 0 means all levels
  List<Map<String, dynamic>> _allQuizzes = [];

  final Map<String, String> subjectDisplayNames = {
    'BM': 'Bahasa Melayu',
    'BI': 'English',
    'Math': 'Mathematics',
    'SJ': 'Sejarah',
    'SC': 'Science',
  };

  final Map<String, Color> _subjectColors = {
    'BM': Colors.purple,
    'BI': Colors.blue,
    'Math': Colors.orange,
    'SJ': Colors.green,
    'SC': Colors.red,
  };

  final List<String> _subjects = ['BM', 'BI', 'Math', 'SJ', 'SC'];

  Future<List<Map<String, dynamic>>> _getMyQuizzes() async {
    final user = _auth.currentUser;
    if (user == null) return [];

    // Get all subjects
    final subjects = ['BM', 'BI', 'Math', 'SJ', 'SC'];
    List<Map<String, dynamic>> myQuizzes = [];

    // Get quizzes from all subjects where educatorID matches current user
    for (String subject in subjects) {
      try {
        final quizSnapshot = await _firestore
            .collection('quiz')
            .doc(subject)
            .collection('quizzes')
            .where('educatorID', isEqualTo: user.uid)
            .get();

        for (var doc in quizSnapshot.docs) {
          final data = doc.data();
          data['subject'] = subject;
          data['documentId'] = doc.id;
          myQuizzes.add(data);
        }
      } catch (e) {
        print('Error fetching quizzes for $subject: $e');
      }
    }

    myQuizzes.sort((a, b) {
      final aTime = a['createdTime'] as Timestamp?;
      final bTime = b['createdTime'] as Timestamp?;

      if (aTime == null && bTime == null) return 0;
      if (aTime == null) return 1;
      if (bTime == null) return -1;

      return bTime.compareTo(aTime);
    });

    _allQuizzes = myQuizzes;
    return myQuizzes;
  }

  List<Map<String, dynamic>> get _filteredQuizzes {
    return _allQuizzes.where((quiz) {
      bool subjectMatch = _selectedSubject == 'All' || quiz['subject'] == _selectedSubject;
      bool levelMatch = _selectedLevel == 0 || quiz['quizLevel'] == _selectedLevel;
      return subjectMatch && levelMatch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Edit My Quizzes',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _getMyQuizzes(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.indigo),
                  ),
                  SizedBox(height: 20),
                  Text(
                    'Loading your quizzes...',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error, size: 64, color: Colors.red[600]),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading quizzes',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.red[600],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snapshot.error}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () {
                      setState(() {}); // Refresh
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo[600],
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.edit_note, size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 20),
                  Text(
                    'No quizzes to edit yet',
                    style: TextStyle(
                      fontSize: 22,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Create some quizzes first to edit them',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            );
          }

          final filteredQuizzes = _filteredQuizzes;

          return Column(
            children: [
              // Filter Section
              Container(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filter Quizzes',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _selectedSubject,
                                isExpanded: true,
                                items: [
                                  const DropdownMenuItem(
                                    value: 'All',
                                    child: Text('All Subjects'),
                                  ),
                                  ..._subjects.map((subject) => DropdownMenuItem(
                                    value: subject,
                                    child: Text(subjectDisplayNames[subject]!),
                                  )),
                                ],
                                onChanged: (value) {
                                  setState(() {
                                    _selectedSubject = value!;
                                  });
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                value: _selectedLevel,
                                isExpanded: true,
                                items: [
                                  const DropdownMenuItem(
                                    value: 0,
                                    child: Text('All Levels'),
                                  ),
                                  ...List.generate(5, (index) => DropdownMenuItem(
                                    value: index + 1,
                                    child: Text('Level ${index + 1}'),
                                  )),
                                ],
                                onChanged: (value) {
                                  setState(() {
                                    _selectedLevel = value!;
                                  });
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Quiz List
              Expanded(
                child: filteredQuizzes.isEmpty
                    ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.quiz_outlined, size: 64, color: Colors.grey[400]),
                      const SizedBox(height: 16),
                      Text(
                        'No quizzes match the selected filters',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                )
                    : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                  itemCount: filteredQuizzes.length,
                  itemBuilder: (context, index) {
                    final quiz = filteredQuizzes[index];
                    final quizId = quiz['documentId'] ?? '';
                    final quizTitle = quiz['quizTitle'] ?? 'Untitled Quiz';
                    final quizChapter = quiz['quizChapter'] ?? 'N/A';
                    final quizLevel = quiz['quizLevel'] ?? 0;
                    final questionCount = quiz['questionCount'] ?? 0;
                    final totalAttempts = quiz['totalAttempts'] ?? 0;
                    final subject = quiz['subject'] ?? 'Unknown';
                    final createdTime = quiz['createdTime'] as Timestamp?;
                    final lastUpdateTime = quiz['lastUpdateTime'] as Timestamp?;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12.0),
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
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => EditQuiz(
                                  quizId: quizId,
                                  subject: subject,
                                ),
                              ),
                            );
                            setState(() {});
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            quizTitle,
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black87,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 4),

                                          Row(
                                            children: [
                                              Icon(Icons.folder, size: 16, color: Colors.grey[600]),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Chapter: $quizChapter',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),

                                          Row(
                                            children: [
                                              Icon(Icons.bar_chart, size: 16, color: Colors.grey[600]),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Level: $quizLevel',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                        ],
                                      ),
                                    ),

                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: _subjectColors[subject] ?? Colors.grey,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Text(
                                        subjectDisplayNames[subject] ?? subject,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                // Statistics Row
                                Row(
                                  children: [
                                    _buildStatCard(
                                      icon: Icons.quiz,
                                      label: 'Questions',
                                      value: '$questionCount',
                                      color: Colors.blue,
                                    ),
                                    const SizedBox(width: 12),
                                    _buildStatCard(
                                      icon: Icons.people,
                                      label: 'Attempts',
                                      value: '$totalAttempts',
                                      color: Colors.green,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),

                                // Dates
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    if (createdTime != null)
                                      Row(
                                        children: [
                                          Icon(Icons.calendar_today, size: 14, color: Colors.grey[500]),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Created at: ${_formatDate(createdTime.toDate())} — ${_formatTime(createdTime.toDate())}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                        ],
                                      ),

                                    SizedBox(height: 10,),

                                    if (lastUpdateTime != null)
                                      Row(
                                        children: [
                                          Icon(Icons.update, size: 14, color: Colors.grey[500]),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Latest Updated: ${_formatDate(lastUpdateTime.toDate())} — ${_formatTime(lastUpdateTime.toDate())}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),

                                const SizedBox(height: 12),

                                // Action indicator
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      'Tap to edit',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.indigo[600],
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.arrow_forward_ios,
                                      size: 14,
                                      color: Colors.indigo[600],
                                    ),
                                  ],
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
        },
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
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            if (value.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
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