import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:learnly/extensions/context_extension.dart';
import 'ForumDetail.dart';
import 'dart:convert';

class ViewMyForumPage extends StatefulWidget {
  const ViewMyForumPage({super.key});

  @override
  State<ViewMyForumPage> createState() => _ViewMyForumPageState();
}

class _ViewMyForumPageState extends State<ViewMyForumPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false;

  Future<Map<String, dynamic>> _getUserData(String userID) async {
    try {
      final educatorDoc = await _firestore
          .collection('educators')
          .where('uid', isEqualTo: userID)
          .limit(1)
          .get();
      if (educatorDoc.docs.isNotEmpty) return educatorDoc.docs.first.data();

      final studentDoc = await _firestore
          .collection('students')
          .where('uid', isEqualTo: userID)
          .limit(1)
          .get();
      if (studentDoc.docs.isNotEmpty) return studentDoc.docs.first.data();

      return {};
    } catch (e) {
      print('Error fetching user data: $e');
      return {};
    }
  }


  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  // Using the same approach as DeleteForum.dart
  Future<void> _editForumPost(String postId) async {
    final _titleController = TextEditingController();
    final _contentController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    try {
      final doc = await _firestore.collection('ForumPosts').doc(postId).get();
      final post = doc.data() as Map<String, dynamic>;
      _titleController.text = post['title'] ?? '';
      _contentController.text = post['content'] ?? '';

      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(context.localizations.editForum),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    labelText: context.localizations.title ?? 'Title',
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a title';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _contentController,
                  decoration: InputDecoration(
                    labelText: context.localizations.content ?? 'Content',
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 5,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter content';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.localizations.cancel ?? 'Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(context);
                  _updateForumPost(postId, _titleController.text.trim(), _contentController.text.trim());
                }
              },
              child: Text(context.localizations.save ?? 'Save'),
            ),
          ],
        ),
      );
    } catch (e) {
      print('Error preparing edit: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error preparing edit: $e')),
      );
    }
  }

  Future<void> _updateForumPost(String postId, String title, String content) async {
    setState(() => _isLoading = true);

    try {
      await _firestore.collection('ForumPosts').doc(postId).update({
        'title': title,
        'content': content,
        'lastUpdateDate': FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Forum post updated successfully')),
      );
    } catch (e) {
      print('Error updating forum post: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating forum post: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteForumPost(String postId, String userRole) async {
    setState(() => _isLoading = true);

    try {
      final user = _auth.currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not authenticated')),
        );
        return;
      }

      await _firestore.collection('ForumPosts').doc(postId).delete();

      final collection = userRole == 'Educator' ? 'educators' : 'students';
      final userDoc = await _firestore
          .collection(collection)
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();
      if (userDoc.docs.isNotEmpty) {
        await _firestore
            .collection(collection)
            .doc(userDoc.docs.first.id)
            .update({
          'forumPostsCount': FieldValue.increment(-1),
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Forum post deleted successfully')),
      );
    } catch (e) {
      print('Error deleting forum post: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting forum post: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.forum_outlined,
            size: 100,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No forum posts yet',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your forum posts will appear here',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'My Forum Posts',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('ForumPosts')
            .where('userID', isEqualTo: _auth.currentUser?.uid ?? '')
            .orderBy('forumPostedDate', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            if (snapshot.error.toString().contains('failed-precondition')) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'An index is required for this query. Please create it in the Firebase Console.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please check the error log for the index creation link.'),
                          ),
                        );
                      },
                      child: const Text('Create Index'),
                    ),
                  ],
                ),
              );
            }
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _buildEmptyState();
          }

          final posts = snapshot.data!.docs;
          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index].data() as Map<String, dynamic>;
              final postId = posts[index].id;
              final userID = post['userID'] as String?;
              final userRole = post['userRole'] as String?;
              final postDate = (post['forumPostedDate'] as Timestamp?)?.toDate() ?? DateTime.now();
              final lastUpdateDate = (post['lastUpdateDate'] as Timestamp?)?.toDate();
              final images = List<String>.from(post['images'] ?? []);

              return FutureBuilder<Map<String, dynamic>>(
                future: _getUserData(userID ?? ''),
                builder: (context, userSnapshot) {
                  final userData = userSnapshot.data ?? {};
                  final userName = userData['userName'] ?? 'Unknown';
                  final userPicture = userData['userPicture'] as String?;

                  return Card(
                    color: Colors.white,
                    margin: const EdgeInsets.symmetric(vertical: 8.0),
                    elevation: 3,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: InkWell(
                      onTap: () {
                        // Navigate to forum detail page
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ForumPostDetailPage(postId: postId),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header with user info and actions
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundImage: userPicture != null && userPicture.isNotEmpty
                                      ? MemoryImage(base64Decode(userPicture))
                                      : const AssetImage('assets/images/defaultUser.png') as ImageProvider,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        userName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  children: [
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: const Icon(Icons.edit, color: Colors.blue),
                                      onPressed: () => _editForumPost(postId),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.red),
                                      onPressed: () async {
                                        final confirm = await showDialog<bool>(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            title: const Text('Confirm Delete'),
                                            content: const Text('Are you sure you want to delete this post?'),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(context, false),
                                                child: Text(context.localizations.cancel ?? 'Cancel'),
                                              ),
                                              TextButton(
                                                onPressed: () => Navigator.pop(context, true),
                                                child: Text(context.localizations.delete ?? 'Delete'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (confirm == true) {
                                          await _deleteForumPost(postId, userRole ?? '');
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Post title
                            Text(
                              post['title'] ?? 'No Title',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Post content preview
                            Text(
                              post['content'] ?? 'No Content',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[700],
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),

                            // Images preview
                            if (images.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                height: 80,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: images.length > 4 ? 4 : images.length,
                                  itemBuilder: (context, imgIndex) {
                                    return Container(
                                      margin: const EdgeInsets.only(right: 8),
                                      child: Stack(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: Image.memory(
                                              base64Decode(images[imgIndex]),
                                              width: 80,
                                              height: 80,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                          if (imgIndex == 3 && images.length > 4)
                                            Container(
                                              width: 80,
                                              height: 80,
                                              decoration: BoxDecoration(
                                                color: Colors.black54,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Center(
                                                child: Text(
                                                  '+${images.length - 4}',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],

                            const SizedBox(height: 12),

                            // Stats
                            Row(
                              children: [
                                Icon(Icons.favorite, size: 16, color: Colors.red),
                                const SizedBox(width: 4),
                                Text('${post['likeCount'] ?? 0}'),
                                const SizedBox(width: 16),
                                Icon(Icons.remove_red_eye, size: 16, color: Colors.grey),
                                const SizedBox(width: 4),
                                Text('${post['viewCount'] ?? 0}'),
                                const SizedBox(width: 16),
                                Icon(Icons.comment, size: 16, color: Colors.blue),
                                const SizedBox(width: 4),
                                Text('${post['commentCount'] ?? 0}'),
                              ],
                            ),

                            const SizedBox(height: 8),

                            // Dates
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.calendar_today, size: 14, color: Colors.grey[600]),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Posted at: ${_formatDate(postDate)} — ${_formatTime(postDate)}',
                                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                    ),
                                  ],
                                ),
                                if (lastUpdateDate != null) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.update, size: 14, color: Colors.grey[600]),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Latest Modified: ${_formatDate(lastUpdateDate)} — ${_formatTime(lastUpdateDate)}',
                                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}