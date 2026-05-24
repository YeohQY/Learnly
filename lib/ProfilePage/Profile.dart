import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:learnly/InteractiveQuestionsModule/Student/Quiz.dart';
import 'package:learnly/NoteManagement/Student/NoteList.dart';
import 'package:learnly/extensions/context_extension.dart';
import 'package:learnly/l10n/l10n.dart';
import 'package:learnly/streams/general_stream.dart';
import 'package:learnly/Login&Register/login.dart';
import 'dart:convert';

import '../Education Forum/EducationForum.dart';
import '../InteractiveQuestionsModule/Educator/PostQuiz.dart';
import '../InteractiveQuestionsModule/EducatorQuiz.dart';
import '../NoteManagement/EducatorNoteManagement.dart';
import 'ChangePassword.dart';
import 'EditProfile.dart';
import 'package:intl/intl.dart';


class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  _ProfilePageState createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, dynamic>? _userData;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final data = await _fetchUserDetails(user.uid);
      setState(() {
        _userData = data;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.indigo[600],
        automaticallyImplyLeading: false,
        elevation: 0,
        centerTitle: true,
        title: Text(
          context.localizations.profile,
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.language, color: Colors.white),
            onPressed: () {
              final currentLang = Localizations.localeOf(context).languageCode;
              String newLang =
                  currentLang == 'en'
                      ? 'ms'
                      : currentLang == 'ms'
                      ? 'zh'
                      : 'en';
              final newLocale = Locale(newLang);
              GeneralStreams.languageStream.add(newLocale);
            },
            tooltip: context.localizations.switchLanguage,
          ),
        ],
      ),
      body:
          user == null
              ? Center(child: Text(context.localizations.noUser))
              : _userData == null
              ? const Center(child: CircularProgressIndicator())
              : FutureBuilder<Map<String, dynamic>?>(
                future: _fetchUserDetails(user.uid),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        '${context.localizations.error}: ${snapshot.error}',
                      ),
                    );
                  }
                  if (!snapshot.hasData || snapshot.data == null) {
                    return Center(
                      child: Text(context.localizations.userDataNotFound),
                    );
                  }

                  final userData = snapshot.data!;
                  final isEducator = userData['userRole'] == 'Educator';

                  return Column(
                    children: <Widget>[
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: <Widget>[
                              const SizedBox(height: 20),
                              CircleAvatar(
                                radius: 50,
                                backgroundImage: MemoryImage(
                                  base64Decode(userData['userPicture']),
                                ),
                              ),

                              const SizedBox(height: 20),
                              Card(
                                color: Colors.white,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        context.localizations.profile,
                                        style:
                                            Theme.of(
                                              context,
                                            ).textTheme.headlineSmall,
                                      ),
                                      const SizedBox(height: 16),
                                      _buildProfileRow(
                                        context.localizations.userId,
                                        userData['userID'],
                                      ),
                                      if (!isEducator)
                                        _buildProfileRow(
                                          context.localizations.studentId,
                                          userData['studentID'],
                                        ),
                                      if (isEducator)
                                        _buildProfileRow(
                                          context.localizations.educatorId,
                                          userData['educatorId'],
                                        ),
                                      _buildProfileRow(
                                        context.localizations.name,
                                        userData['userName'],
                                      ),
                                      _buildProfileRow(
                                        context.localizations.email,
                                        user.email,
                                      ),

                                      _buildProfileRow(
                                        context.localizations.joinedOn,
                                        DateFormat('dd-MM-yyyy').format(
                                            (userData['registrationTime'] as Timestamp).toDate()
                                        ),
                                      ),

                                      if (!isEducator) ...[],
                                      if (isEducator) ...[
                                        _buildProfileRow(
                                          context.localizations.institution,
                                          userData['institution'],
                                        ),
                                        _buildProfileRow(
                                          context.localizations.qualification,
                                          userData['qualification'],
                                        ),
                                        const SizedBox(height: 16),

                                        // Qualification Document Section
                                        const SizedBox(height: 16),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Text(
                                              context
                                                  .localizations
                                                  .qualificationDocument,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                            const SizedBox(height: 8),
                                            GestureDetector(
                                              onTap:
                                                  () => _showFullScreenImage(
                                                    context,
                                                    userData['qualificationDocument'],
                                                  ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      12,
                                                    ), // Adjust radius as needed
                                                child: Image.memory(
                                                  base64Decode(
                                                    userData['qualificationDocument'],
                                                  ),
                                                  height: 200,
                                                  fit: BoxFit.contain,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              // Action Buttons
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Column(
                                  children: <Widget>[
                                    ElevatedButton(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder:
                                                (context) => EditProfilePage(
                                                  userData: _userData!,
                                                  onUpdate: _fetchUserData,
                                                ),
                                          ),
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        minimumSize: const Size(200, 50),
                                        backgroundColor: Colors.blueAccent,
                                        foregroundColor: Colors.grey[50],
                                      ),
                                      child: Text(
                                        context.localizations.editInfo,
                                      ),
                                    ),
                                    const SizedBox(height: 10),

                                    ElevatedButton(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder:
                                                (context) =>
                                                    const ChangePasswordPage(),
                                          ),
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        minimumSize: const Size(200, 50),
                                        backgroundColor: Colors.grey,
                                        foregroundColor: Colors.grey[50],
                                      ),
                                      child: Text(
                                        context.localizations.changepassword,
                                      ),
                                    ),
                                    const SizedBox(height: 10),

                                    ElevatedButton(
                                      onPressed: () async {
                                        await FirebaseAuth.instance.signOut();
                                        Navigator.pushReplacement(
                                          context,
                                          MaterialPageRoute(
                                            builder:
                                                (context) =>
                                                    const LoginScreen(),
                                          ),
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        foregroundColor: Colors.grey[50],
                                        minimumSize: const Size(350, 50),
                                      ),
                                      child: Text(context.localizations.logOut),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Bottom Navigation
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          border: Border(
                            top: BorderSide(
                              color: Theme.of(context).dividerColor,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: <Widget>[
                            IconButton(
                              icon: const Icon(Icons.description),
                              onPressed: () {
                                if (isEducator) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) =>
                                              const EducatorNoteManagement(),
                                    ),
                                  );
                                } else {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) => const NoteListPage(),
                                    ),
                                  );
                                }
                              },
                              tooltip: context.localizations.materials,
                            ),

                            IconButton(
                              icon: const Icon(Icons.quiz),
                              onPressed: () {
                                if (isEducator) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) =>
                                              const EducatorQuizManagement(),
                                    ),
                                  );
                                } else {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) => const QuizListPage(),
                                    ),
                                  );
                                }
                              },
                              tooltip: context.localizations.quiz,
                            ),
                            IconButton(
                              icon: const Icon(Icons.forum),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (context) => const EducationForum(),
                                  ),
                                );
                              },
                              tooltip: context.localizations.forum,
                            ),
                            IconButton(
                              color: Colors.blue,
                              icon: const Icon(Icons.person),
                              onPressed: () {},
                              tooltip: context.localizations.profile,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
    );
  }

  Widget _buildProfileRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value ?? 'N/A')),
        ],
      ),
    );
  }

  void _showFullScreenImage(BuildContext context, String base64Image) {
    showDialog(
      context: context,
      builder:
          (context) => Dialog(
            child: InteractiveViewer(
              panEnabled: true,
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.memory(
                base64Decode(base64Image),
                fit: BoxFit.contain,
              ),
            ),
          ),
    );
  }

  Future<Map<String, dynamic>?> _fetchUserDetails(String uid) async {
    try {
      QuerySnapshot snapshot =
          await FirebaseFirestore.instance
              .collection('students')
              .where('uid', isEqualTo: uid)
              .limit(1)
              .get();

      if (snapshot.docs.isEmpty) {
        snapshot =
            await FirebaseFirestore.instance
                .collection('educators')
                .where('uid', isEqualTo: uid)
                .limit(1)
                .get();
      }

      if (snapshot.docs.isNotEmpty) {
        return snapshot.docs.first.data() as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      print('Error fetching user details: $e');
      return null;
    }
  }
}
