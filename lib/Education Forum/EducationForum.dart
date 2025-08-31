import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:learnly/Education%20Forum/DeleteForum.dart';
import 'package:learnly/Education%20Forum/PostForum.dart';
import 'package:learnly/Education%20Forum/ViewForum.dart';
import 'package:learnly/Education%20Forum/ViewMyForum.dart';
import 'package:learnly/extensions/context_extension.dart';
import '../InteractiveQuestionsModule/EducatorQuiz.dart';
import '../InteractiveQuestionsModule/Student/Quiz.dart';
import '../NoteManagement/EducatorNoteManagement.dart';
import '../NoteManagement/Student/NoteList.dart';
import '../ProfilePage/Profile.dart';

class EducationForum extends StatefulWidget {
  const EducationForum({super.key});

  @override
  State<EducationForum> createState() => _EducationForum();
}

class _EducationForum extends State<EducationForum> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String? userRole;

  @override
  void initState() {
    super.initState();
  }

  Stream<DocumentSnapshot> _getUserForumPostStream() {
    final user = _auth.currentUser;
    if (user == null) return const Stream.empty();
    final educatorStream =
        _firestore
            .collection('educators')
            .where('uid', isEqualTo: user.uid)
            .limit(1)
            .snapshots();
    userRole = 'Educator';
    return educatorStream.asyncExpand((educatorSnapshot) {

      if (educatorSnapshot.docs.isNotEmpty) {
        return Stream.value(educatorSnapshot.docs.first);
      }
      final studentStream =
          _firestore
              .collection('students')
              .where('uid', isEqualTo: user.uid)
              .limit(1)
              .snapshots();
      userRole = 'Student';
      return studentStream.map((studentSnapshot) => studentSnapshot.docs.first);
    });
  }

  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          context.localizations.educationForum,
          style: const TextStyle(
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
              stream: _getUserForumPostStream(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text('Forum display Error: ${snapshot.error}');
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const CircularProgressIndicator();
                }
                final forumPostCount = snapshot.data!['forumPostsCount'] ?? 0;
                return Text(
                  '${context.localizations.forumPostsCount}: $forumPostCount',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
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
                    MaterialPageRoute(builder: (context) => PostForumPage()),
                  );
                },

                icon: Icon(
                  Icons.add,
                  color: Colors.white70,
                ),

                label: Text(
                  context.localizations.postnewforum,
                  style: const TextStyle(fontSize: 18),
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
                    MaterialPageRoute(builder: (context) => ViewForumPage()),
                  );
                },

                icon: Icon(
                  Icons.remove_red_eye,
                  color: Colors.white70,
                ),

                label: Text(
                  context.localizations.viewforumthread,
                  style: const TextStyle(fontSize: 18),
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
                    MaterialPageRoute(builder: (context) => ViewMyForumPage()),
                  );
                },

                icon: Icon(
                  Icons.edit,
                  color: Colors.white70,
                ),
                label: Text(
                  context.localizations.viewmyforum,
                  style: const TextStyle(fontSize: 18),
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
                if (userRole == 'Educator') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const EducatorNoteManagement(),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const NoteListPage(),
                    ),
                  );
                }
              },
              tooltip: context.localizations.materials,
            ),
            IconButton(
              icon: const Icon(Icons.quiz),
              onPressed: () {
                if (userRole == 'Educator') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const EducatorQuizManagement(),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const QuizListPage(),
                    ),
                  );
                }
              },
              tooltip: context.localizations.quiz,
            ),
            IconButton(
              color: Colors.blue,
              icon: const Icon(Icons.forum),
              onPressed: () {},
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
