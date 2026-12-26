import 'package:flutter/cupertino.dart';

/// Centralized Apple SF-style [CupertinoIcons] tokens and sizing for Study Vault.
class AppIcons {
  AppIcons._();

  // Standard Icon Sizes
  static const double xs = 14;
  static const double sm = 16;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 28;
  static const double xxl = 32;

  // Primary Navigation Icons
  static const IconData home = CupertinoIcons.house;
  static const IconData homeActive = CupertinoIcons.house_fill;

  static const IconData subjects = CupertinoIcons.book;
  static const IconData subjectsActive = CupertinoIcons.book_fill;

  static const IconData inbox = CupertinoIcons.tray;
  static const IconData inboxActive = CupertinoIcons.tray_fill;

  static const IconData vault = CupertinoIcons.folder;
  static const IconData vaultActive = CupertinoIcons.folder_fill;

  static const IconData library_ = CupertinoIcons.book;
  static const IconData libraryActive = CupertinoIcons.book_fill;

  static const IconData shared = CupertinoIcons.person_2;
  static const IconData sharedActive = CupertinoIcons.person_2_fill;

  static const IconData profile = CupertinoIcons.person;
  static const IconData profileActive = CupertinoIcons.person_fill;

  // Primary Action Icons
  static const IconData search = CupertinoIcons.search;
  static const IconData add = CupertinoIcons.plus;
  static const IconData settings = CupertinoIcons.gear;
  static const IconData settingsActive = CupertinoIcons.gear_solid;
  static const IconData filter = CupertinoIcons.slider_horizontal_3;
  static const IconData sort = CupertinoIcons.arrow_up_arrow_down;
  static const IconData back = CupertinoIcons.chevron_back;
  static const IconData forward = CupertinoIcons.chevron_forward;
  static const IconData chevronRight = CupertinoIcons.chevron_forward;
  static const IconData chevronLeft = CupertinoIcons.chevron_back;
  static const IconData chevronDown = CupertinoIcons.chevron_down;
  static const IconData chevronUp = CupertinoIcons.chevron_up;
  static const IconData more = CupertinoIcons.ellipsis;
  static const IconData moreVertical = CupertinoIcons.ellipsis_vertical;
  static const IconData share = CupertinoIcons.share;
  static const IconData download = CupertinoIcons.cloud_download;
  static const IconData delete = CupertinoIcons.trash;
  static const IconData edit = CupertinoIcons.pencil;
  static const IconData close = CupertinoIcons.xmark;
  static const IconData check = CupertinoIcons.checkmark;

  // Content & File Type Icons
  static const IconData folder = CupertinoIcons.folder_fill;
  static const IconData document = CupertinoIcons.doc_text;
  static const IconData note = CupertinoIcons.doc_richtext;
  static const IconData pdf = CupertinoIcons.doc_text_fill;
  static const IconData image = CupertinoIcons.photo;
  static const IconData audio = CupertinoIcons.mic;
  static const IconData camera = CupertinoIcons.camera;

  // Feedback & Status Icons
  static const IconData error = CupertinoIcons.exclamationmark_circle;
  static const IconData warning = CupertinoIcons.exclamationmark_triangle;
  static const IconData info = CupertinoIcons.info;
  static const IconData success = CupertinoIcons.checkmark_circle;

  // Form Field Icons
  static const IconData eye = CupertinoIcons.eye;
  static const IconData eyeOff = CupertinoIcons.eye_slash;
  static const IconData email = CupertinoIcons.mail;
  static const IconData lock = CupertinoIcons.lock;
}
