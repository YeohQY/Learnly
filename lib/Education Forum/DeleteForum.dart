import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:learnly/extensions/context_extension.dart';

class DeleteForumPage extends StatefulWidget {
  const DeleteForumPage({super.key});

  @override
  State<DeleteForumPage> createState() => _DeleteForumPageState();
}

class _DeleteForumPageState extends State<DeleteForumPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false;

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
          title: Text(context.localizations.editForum ?? 'Edit Forum Post'),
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
                      return 'Please enter a content';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.localizations.deleteForum ?? 'Delete My Forum Posts'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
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
            return const Center(child: Text('No forum posts to delete'));
          }

          final posts = snapshot.data!.docs;
          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index].data() as Map<String, dynamic>;
              final postId = posts[index].id;
              final userRole = post['userRole'] as String?;
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 8.0),
                child: ListTile(
                  title: Text(post['title'] ?? 'No Title'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.favorite, size: 16, color: Colors.red),
                          const SizedBox(width: 4),
                          Text('${post['likeCount'] ?? 0}'),
                          const SizedBox(width: 16),
                          const Icon(Icons.remove_red_eye, size: 16, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text('${post['viewCount'] ?? 0}'),
                          const SizedBox(width: 16),
                          const Icon(Icons.comment, size: 16, color: Colors.blue),
                          const SizedBox(width: 4),
                          Text('${post['commentCount'] ?? 0}'),
                        ],
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
                ),
              );
            },
          );
        },
      ),
    );
  }
}