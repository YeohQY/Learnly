import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:learnly/Education%20Forum/EducationForum.dart';
import 'package:learnly/InteractiveQuestionsModule/Educator/PostQuiz.dart';
import 'package:learnly/InteractiveQuestionsModule/Educator/ViewMyEditQuiz.dart';
import 'package:learnly/InteractiveQuestionsModule/Educator/ViewMyQuiz.dart';
import 'package:learnly/InteractiveQuestionsModule/Student/Quiz.dart';
import 'package:learnly/InteractiveQuestionsModule/Student/StudentSummary.dart';
import 'package:learnly/extensions/context_extension.dart';
import '../NoteManagement/EducatorNoteManagement.dart';
import '../ProfilePage/Profile.dart';
import 'package:rxdart/rxdart.dart';


class EducatorQuizManagement extends StatefulWidget {
  const EducatorQuizManagement({super.key});

  @override
  State<EducatorQuizManagement> createState() => _EducatorQuizManagement();
}

class _EducatorQuizManagement extends State<EducatorQuizManagement> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
  }

  Stream<DocumentSnapshot> _getEducatorStream() {
    final user = _auth.currentUser;
    if (user != null) {
      return _firestore
          .collection('educators')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .snapshots()
          .map((snapshot) => snapshot.docs.first);
    }
    return const Stream.empty();
  }

  Stream<Map<String, int>> _getQuizCountsBySubject() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value({});

    final bmStream = _firestore
        .collection('quiz')
        .doc('BM')
        .collection('quizzes')
        .where('educatorID', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);

    final biStream = _firestore
        .collection('quiz')
        .doc('BI')
        .collection('quizzes')
        .where('educatorID', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);

    final mathStream = _firestore
        .collection('quiz')
        .doc('Math')
        .collection('quizzes')
        .where('educatorID', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);

    final sjStream = _firestore
        .collection('quiz')
        .doc('SJ')
        .collection('quizzes')
        .where('educatorID', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);

    final scStream = _firestore
        .collection('quiz')
        .doc('SC')
        .collection('quizzes')
        .where('educatorID', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);

    return CombineLatestStream.list<int>([
      bmStream,
      biStream,
      mathStream,
      sjStream,
      scStream,
    ]).map((counts) {
      return {
        'BM': counts[0],
        'BI': counts[1],
        'Math': counts[2],
        'SJ': counts[3],
        'SC': counts[4],
      };
    });
  }


  @override
  Widget build(BuildContext context) {

    final Map<String, Color> subjectColors = {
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
      appBar: AppBar(
        title: const Text(
          'Interactive Quiz Module',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 40),

            StreamBuilder<DocumentSnapshot>(
              stream: _getEducatorStream(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text('Error: ${snapshot.error}');
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const CircularProgressIndicator();
                }

                if (!snapshot.hasData || snapshot.data == null) {
                  return const Text('No data available');
                }

                final materialsCount =
                    snapshot.data!['quizPostedCount'] ?? 0;

                return Text(
                  'Total number of quiz published: $materialsCount',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                );
              },
            ),
            const SizedBox(height: 40),

            StreamBuilder<Map<String, int>>(
              stream: _getQuizCountsBySubject(),
              builder: (context, subjectSnapshot) {
                if (subjectSnapshot.hasError) {
                  return Text('Error: ${subjectSnapshot.error}');
                }

                if (subjectSnapshot.connectionState == ConnectionState.waiting) {
                  return const CircularProgressIndicator();
                }

                final subjectCounts = subjectSnapshot.data ?? {};

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const SizedBox(width: 10), // space before first subject
                      ...subjectCounts.entries
                          .where((entry) => entry.value > 0) // hide if count is 0
                          .map((entry) {
                        final subject = entry.key;
                        final count = entry.value;
                        return Container(
                          margin: const EdgeInsets.only(right: 10), // spacing between items
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: subjectColors[subject]?.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: subjectColors[subject]!,
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: subjectColors[subject]!.withOpacity(0.15),
                                blurRadius: 6,
                                offset: const Offset(2, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.book, // can be customized per subject
                                size: 16,
                                color: subjectColors[subject],
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${subjectDisplayNames[subject]}: $count',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: subjectColors[subject],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ],
                  ),
                );

              },
            ),

            const SizedBox(height: 40),

            SizedBox(
              width: 300,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => PostQuizPage()),
                  );
                },
                icon: Icon(
                  Icons.add,
                  color: Colors.white70,
                ),
                label: const Text(
                  'Post a Quiz',
                  style: TextStyle(fontSize: 18),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.grey[50],
                  padding: const EdgeInsets.symmetric(
                    vertical: 15,
                    horizontal: 20,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 40),

            SizedBox(
              width: 300,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => ViewMyQuiz()),
                  );
                },
                icon: Icon(
                  Icons.remove_red_eye_outlined,
                  color: Colors.white70,
                ),
                label: const Text(
                  'View My Quizzes',
                  style: TextStyle(fontSize: 18),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.grey[50],
                  padding: const EdgeInsets.symmetric(
                    vertical: 15,
                    horizontal: 20,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 40),

            SizedBox(
              width: 300,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => ViewMyEditQuiz()),
                  );
                },
                icon: Icon(
                  Icons.edit,
                  color: Colors.white70,
                ),
                label: const Text(
                  'Edit/Remove My Quizzes',
                  style: TextStyle(fontSize: 18),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.grey[50],
                  padding: const EdgeInsets.symmetric(
                    vertical: 15,
                    horizontal: 20,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),

            /*

            const SizedBox(height: 40),
            const SizedBox(height: 40),

            SizedBox(
              width: 300,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => QuizListPage()),
                  );
                },
                icon: const Icon(Icons.delete),
                label: const Text(
                  'Student Test',
                  style: TextStyle(fontSize: 18),
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    vertical: 15,
                    horizontal: 20,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 40),

            SizedBox(
              width: 300,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => StudentSummaryPage()),
                  );
                },
                icon: const Icon(Icons.delete),
                label: const Text(
                  'Piechart Test',
                  style: TextStyle(fontSize: 18),
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    vertical: 15,
                    horizontal: 20,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),


             */
          ],
        ),
      ),

      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(
            top: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: <Widget>[
            IconButton(
              icon: const Icon(Icons.description),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => EducatorNoteManagement()),
                );
              },
              tooltip: context.localizations.materials,
            ),
            IconButton(
              icon: const Icon(Icons.quiz),
              color: Colors.blue,
              onPressed: () {},
              tooltip: context.localizations.quiz,
            ),
            IconButton(
              icon: const Icon(Icons.forum),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => EducationForum()),
                );
              },
              tooltip: context.localizations.forum,
            ),
            IconButton(
              icon: const Icon(Icons.person),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => ProfilePage()),
                );
              },
              tooltip: context.localizations.profile,
            ),
          ],
        ),
      ),
    );
  }
}
