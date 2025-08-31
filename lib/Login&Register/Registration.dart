import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'dart:typed_data';

import '../main.dart';
import 'login.dart';

class EmailRegistrationPage extends StatefulWidget {
  const EmailRegistrationPage({super.key});

  @override
  State<EmailRegistrationPage> createState() => _EmailRegistrationPageState();
}

class _EmailRegistrationPageState extends State<EmailRegistrationPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _institutionController = TextEditingController();
  final _qualificationController = TextEditingController();

  String? _selectedRole;
  bool _isLoading = false;
  String? _errorMessage;
  bool _obscurePassword = true;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String _qualificationBase64 = ''; // To store the base64 encoded qualification
  String _userProfileBase64 = '';

  // Constants for ID prefixes and lengths
  static const String _userIdPrefix = 'U';
  static const String _studentIdPrefix = 'S';
  static const String _educatorIdPrefix = 'E';
  static const int _idLength = 8; // For user ID
  static const int _roleIdLength = 8; // For student and educator IDs

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadDefaultProfileImage();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadDefaultProfileImage() async {
    try {
      final ByteData imageData = await rootBundle.load('assets/images/defaultUser.png');
      final Uint8List bytes = imageData.buffer.asUint8List();
      setState(() {
        _userProfileBase64 = base64Encode(bytes);
      });
    } catch (e) {
      print('Error loading default profile image: $e');
      // Fallback to empty string or handle error
    }
  }

  Future<String> _getNextId(String collection, String prefix, int length) async {
    final counterRef = _firestore.collection('counters').doc(collection);
    return _firestore.runTransaction<String>((transaction) async {
      final snapshot = await transaction.get(counterRef);
      int nextId = snapshot.exists ? snapshot.get('count') + 1 : 1;
      transaction.set(counterRef, {'count': nextId}, SetOptions(merge: true));
      return '$prefix${nextId.toString().padLeft(length, '0')}';
    });
  }

  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      final bytes = await pickedFile.readAsBytes();
      setState(() {
        _qualificationBase64 = base64Encode(bytes);
      });
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedRole == null) {
      setState(() {
        _errorMessage = 'Please choose a role';
      });
      return;
    }

    if (_selectedRole == 'Educator' && _qualificationBase64.isEmpty) {
      setState(() {
        _errorMessage = 'Please upload a qualification for Educator role';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Create user and send verification email once
      final userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final user = userCredential.user;
      if (user != null) {
        await user.sendEmailVerification(); // Send verification email once
        await user.reload(); // Refresh user state

        // Generate next IDs
        String userId = await _getNextId('users', _userIdPrefix, _idLength);
        String roleId;
        if (_selectedRole == 'Student') {
          roleId = await _getNextId('students', _studentIdPrefix, _roleIdLength);
        } else {
          roleId = await _getNextId('educators', _educatorIdPrefix, _roleIdLength);
        }

        // Store user data in the appropriate collection with userId as document ID
        if (_selectedRole == 'Student') {
          await _firestore.collection('students').doc(userId).set({
            'uid': user.uid,
            'userID': userId,
            'userName': _nameController.text.trim(),
            'userEmail': _emailController.text.trim(),
            'userPassword': _passwordController.text.trim(),
            'userPicture': _userProfileBase64,
            'userRole': 'Student',
            'preferredLanguage': 'en',
            'forumPostsCount': 0,
            'registrationTime': FieldValue.serverTimestamp(),
            'lastLogin': FieldValue.serverTimestamp(),


            'studentID': roleId,
            'streakCount': 0,
            'totalPoint': 0,
          });
        } else if (_selectedRole == 'Educator') {
          await _firestore.collection('educators').doc(userId).set({
            'uid': user.uid,
            'userID': userId,
            'userName': _nameController.text.trim(),
            'userEmail': _emailController.text.trim(),
            'userPassword': _passwordController.text.trim(),
            'userPicture': _userProfileBase64,
            'userRole': 'Educator',
            'preferredLanguage': 'en',
            'forumPostsCount': 0,
            'registrationTime': FieldValue.serverTimestamp(),
            'lastLogin': FieldValue.serverTimestamp(),


            'educatorId': roleId,
            'institution': _institutionController.text.trim(),
            'qualification': _qualificationController.text.trim(),
            'qualificationDocument': _qualificationBase64,
            'materialsPostedCount': 0,
            'quizPostedCount': 0,
          });
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Verification email sent! Please check your inbox.',
              style: TextStyle(color: Colors.white), // Keep text white for contrast
            ),
            backgroundColor: Colors.green, // Green background
          ),
        );


        // Navigate back to MyHomePage
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = _getErrorMessage(e.code);
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Registration failed: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _getErrorMessage(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'This email is already registered';
      case 'invalid-email':
        return 'Please enter a valid email';
      case 'weak-password':
        return 'Password should be at least 6 characters';
      case 'network-request-failed':
        return 'Network error. Please check your connection';
      default:
        return 'Registration failed: $code';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.indigo[600],
        automaticallyImplyLeading: false,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_outlined, color: Colors.black),
          onPressed: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => MyApp()),
            );
          },
        ),
        title: Text(
          'Registration New Account',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: Colors.red[700]),
                    ),
                  ),
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey[300],
                    hintText: 'Name',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailController,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey[300],
                    hintText: 'Email',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey[300],
                    hintText: 'Password',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                  ),
                  obscureText: _obscurePassword,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a password';
                    }
                    if (value.length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirmPasswordController,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey[300],
                    hintText: 'Confirm Password',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                  ),
                  obscureText: _obscurePassword,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please confirm your password';
                    }
                    if (value != _passwordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                const Text('Choose your role:'),
                Row(
                  children: [
                    Expanded(
                      child: RadioListTile<String>(
                        title: const Text('Student'),
                        value: 'Student',
                        groupValue: _selectedRole,
                        activeColor: Colors.blueAccent,
                        onChanged: (value) {
                          setState(() {
                            _selectedRole = value;
                            _qualificationBase64 = '';
                          });
                        },
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<String>(
                        title: const Text('Educator'),
                        value: 'Educator',
                        groupValue: _selectedRole,
                        activeColor: Colors.blueAccent,
                        onChanged: (value) {
                          setState(() {
                            _selectedRole = value;
                          });
                        },
                      ),
                    ),
                  ],
                ),
                if (_selectedRole == 'Educator')
                  Column(
                    children: [
                      const SizedBox(height: 24),

                      TextFormField(
                        controller: _institutionController,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.grey[300],
                          hintText: 'Institution',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your institution jobs';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 24),

                      TextFormField(
                        controller: _qualificationController,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.grey[300],
                          hintText: 'Qualification',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your qualification level';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),


                      ElevatedButton(
                        onPressed: _pickImage,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text('Upload Qualification'),
                      ),
                      if (_qualificationBase64.isNotEmpty)
                        Text('\n Qualification Document Uploaded Successfully!', style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),),

                    ],
                  ),

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _register,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : const Text(
                      'Register',
                      style: TextStyle(fontSize: 18, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => LoginScreen()),
                    );
                  },
                  child: const Text(
                    'Already have an account? Click here...',
                    style: TextStyle(color: Colors.blue),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}