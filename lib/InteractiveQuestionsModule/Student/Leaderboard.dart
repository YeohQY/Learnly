import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LeaderboardPage extends StatefulWidget {
  final String quizId;
  final String subject;
  final String quizTitle;

  const LeaderboardPage({
    super.key,
    required this.quizId,
    required this.subject,
    required this.quizTitle,
  });

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<LeaderboardEntry> _leaderboard = [];
  bool _isLoading = true;
  int _currentUserRank = -1;
  LeaderboardEntry? _currentUserEntry;

  @override
  void initState() {
    super.initState();
    _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    setState(() => _isLoading = true);

    try {
      final user = _auth.currentUser;
      if (user == null) {
        setState(() => _isLoading = false);
        return;
      }

      // Get all attempts for this quiz
      final attemptsSnapshot = await _firestore
          .collection('quiz')
          .doc(widget.subject)
          .collection('quizzes')
          .doc(widget.quizId)
          .collection('attempts')
          .where('completed', isEqualTo: true)
          .orderBy('score', descending: true)
          .orderBy('timestamp', descending: false) // Earlier submission wins for same score
          .get();

      Map<String, LeaderboardEntry> userBestScores = {};

      // Process attempts to get best score for each user
      for (var doc in attemptsSnapshot.docs) {
        final data = doc.data();
        final userId = data['userId'] ?? '';
        final userEmail = data['userEmail'] ?? '';
        final score = (data['score'] ?? 0.0).toDouble();
        final pointsEarned = data['pointsEarned'] ?? 0;
        final timestamp = data['timestamp'] as Timestamp?;

        if (userId.isEmpty) continue;

        // Keep the best score for each user
        if (!userBestScores.containsKey(userId) ||
            userBestScores[userId]!.score < score ||
            (userBestScores[userId]!.score == score &&
                timestamp != null &&
                userBestScores[userId]!.timestamp != null &&
                timestamp.compareTo(userBestScores[userId]!.timestamp!) < 0)) {

          // Get user info
          String userName = 'Unknown User';
          String userPicture = '';

          try {
            final studentQuery = await _firestore
                .collection('students')
                .where('uid', isEqualTo: userId)
                .limit(1)
                .get();

            if (studentQuery.docs.isNotEmpty) {
              final studentData = studentQuery.docs.first.data();
              userName = studentData['userName'] ?? userEmail.split('@')[0];
              userPicture = studentData['userPicture'] ?? '';
            }
          } catch (e) {
            print('Error fetching user data for $userId: $e');
          }

          userBestScores[userId] = LeaderboardEntry(
            userId: userId,
            userName: userName,
            userEmail: userEmail,
            userPicture: userPicture,
            score: score,
            pointsEarned: pointsEarned,
            timestamp: timestamp,
          );
        }
      }

      // Convert to list and sort
      _leaderboard = userBestScores.values.toList();
      _leaderboard.sort((a, b) {
        // First sort by score (descending)
        final scoreComparison = b.score.compareTo(a.score);
        if (scoreComparison != 0) return scoreComparison;

        // If scores are equal, sort by timestamp (ascending - earlier is better)
        if (a.timestamp != null && b.timestamp != null) {
          return a.timestamp!.compareTo(b.timestamp!);
        }
        return 0;
      });

      // Find current user's rank
      _currentUserRank = -1;
      _currentUserEntry = null;

      for (int i = 0; i < _leaderboard.length; i++) {
        if (_leaderboard[i].userId == user.uid) {
          _currentUserRank = i + 1;
          _currentUserEntry = _leaderboard[i];
          break;
        }
      }

      print('Leaderboard loaded: ${_leaderboard.length} entries');
      print('Current user rank: $_currentUserRank');

    } catch (e) {
      print('Error loading leaderboard: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading leaderboard: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Color _getRankColor(int rank) {
    switch (rank) {
      case 1:
        return Colors.amber; // Gold
      case 2:
        return Colors.grey; // Silver
      case 3:
        return Colors.brown; // Bronze
      default:
        return Colors.black54;
    }
  }

  IconData _getRankIcon(int rank) {
    switch (rank) {
      case 1:
        return Icons.emoji_events; // Trophy
      case 2:
        return Icons.military_tech; // Medal
      case 3:
        return Icons.military_tech; // Medal
      default:
        return Icons.person;
    }
  }

  Widget _buildRankBadge(int rank) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: _getRankColor(rank),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: _getRankColor(rank).withOpacity(0.3),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: rank <= 3
            ? Icon(
          _getRankIcon(rank),
          color: Colors.white,
          size: 20,
        )
            : Text(
          '$rank',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Leaderboard',
          style: TextStyle(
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
          // Quiz Info Header
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.indigo[600],
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
              child: Column(
                children: [
                  Text(
                    widget.quizTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (_currentUserRank > 0) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.person,
                            color: Colors.white.withOpacity(0.9),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Your Current Rank: $_currentUserRank',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Leaderboard List
          Expanded(
            child: _isLoading
                ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.indigo),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Loading leaderboard...',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            )
                : _leaderboard.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.leaderboard,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'No attempts yet',
                    style: TextStyle(
                      fontSize: 22,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Be the first to take this quiz!',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: _leaderboard.length,
              itemBuilder: (context, index) {
                final entry = _leaderboard[index];
                final rank = index + 1;
                final isCurrentUser = entry.userId == _auth.currentUser?.uid;

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: isCurrentUser ? Colors.blue[50] : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: isCurrentUser
                        ? Border.all(color: Colors.blue[300]!, width: 2)
                        : null,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.1),
                        spreadRadius: 1,
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        // Rank Badge
                        _buildRankBadge(rank),

                        const SizedBox(width: 12),

                        // User Avatar
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: Colors.grey[200],
                          backgroundImage: entry.userPicture.isNotEmpty
                              ? MemoryImage(
                              const Base64Decoder().convert(entry.userPicture)
                          )
                              : null,
                          child: entry.userPicture.isEmpty
                              ? Icon(
                            Icons.person,
                            color: Colors.grey[600],
                            size: 24,
                          )
                              : null,
                        ),

                        const SizedBox(width: 12),

                        // User Info
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      entry.userName,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: isCurrentUser
                                            ? Colors.blue[700]
                                            : Colors.black87,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (isCurrentUser)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.blue[600],
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Text(
                                        'You',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  if (entry.timestamp != null) ...[
                                    Icon(
                                      Icons.calendar_today,
                                      size: 14,
                                      color: Colors.grey[500],
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _formatDate(entry.timestamp!.toDate()),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[500],
                                      ),
                                    ),
                                  ],
                                ],
                              ),

                              Row(
                                children: [
                                  Icon(
                                    Icons.access_time,
                                    size: 14,
                                    color: Colors.grey[500],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _formatTime(entry.timestamp!.toDate()),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                ],
                              )
                            ],
                          ),
                        ),

                        // Score
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _getScoreColor(entry.score).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _getScoreColor(entry.score).withOpacity(0.3),
                            ),
                          ),
                          child: Text(
                            '${entry.score.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _getScoreColor(entry.score),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 70) return Colors.green;
    if (score >= 50) return Colors.orange;
    return Colors.red;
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

class LeaderboardEntry {
  final String userId;
  final String userName;
  final String userEmail;
  final String userPicture;
  final double score;
  final int pointsEarned;
  final Timestamp? timestamp;

  LeaderboardEntry({
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.userPicture,
    required this.score,
    required this.pointsEarned,
    this.timestamp,
  });
}