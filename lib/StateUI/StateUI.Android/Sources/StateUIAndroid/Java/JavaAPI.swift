// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIAndroid
import StateUI

/// The Java classes and methods the host calls, each looked up once, on the main thread.
@MainActor
enum JavaAPI {
    // MARK: - android.view

    static let view = Java.findClass("android/view/View")
    static let newView = Java.method(view, "<init>", "(Landroid/content/Context;)V")
    static let setTooltipText = Java.method(view, "setTooltipText", "(Ljava/lang/CharSequence;)V")
    static let getTooltipText = Java.method(view, "getTooltipText", "()Ljava/lang/CharSequence;")
    static let setContentDescription = Java.method(view, "setContentDescription", "(Ljava/lang/CharSequence;)V")
    static let viewGroup = Java.findClass("android/view/ViewGroup")
    static let setVisibility = Java.method(view, "setVisibility", "(I)V")
    static let getVisibility = Java.method(view, "getVisibility", "()I")
    static let setAlpha = Java.method(view, "setAlpha", "(F)V")
    static let getAlpha = Java.method(view, "getAlpha", "()F")
    static let getLeft = Java.method(view, "getLeft", "()I")
    static let getTop = Java.method(view, "getTop", "()I")
    static let getWidth = Java.method(view, "getWidth", "()I")
    static let getBaseline = Java.method(view, "getBaseline", "()I")
    static let getHeight = Java.method(view, "getHeight", "()I")
    static let getRight = Java.method(view, "getRight", "()I")
    static let getBottom = Java.method(view, "getBottom", "()I")
    static let setEnabled = Java.method(view, "setEnabled", "(Z)V")
    static let isEnabled = Java.method(view, "isEnabled", "()Z")
    static let setBackgroundColor = Java.method(view, "setBackgroundColor", "(I)V")
    static let getBackground = Java.method(view, "getBackground", "()Landroid/graphics/drawable/Drawable;")
    static let setBackground = Java.method(view, "setBackground", "(Landroid/graphics/drawable/Drawable;)V")
    static let findFocus = Java.method(view, "findFocus", "()Landroid/view/View;")
    static let requestFocus = Java.method(view, "requestFocus", "()Z")
    static let hasFocus = Java.method(view, "hasFocus", "()Z")
    static let isAttachedToWindow = Java.method(view, "isAttachedToWindow", "()Z")
    static let setClipBounds = Java.method(view, "setClipBounds", "(Landroid/graphics/Rect;)V")
    static let graphicsRect = Java.findClass("android/graphics/Rect")
    static let newGraphicsRect = Java.method(graphicsRect, "<init>", "(IIII)V")
    static let colorDrawable = Java.findClass("android/graphics/drawable/ColorDrawable")
    static let newColorDrawable = Java.method(colorDrawable, "<init>", "(I)V")
    static let setPadding = Java.method(view, "setPadding", "(IIII)V")
    static let setClipToPadding = Java.method(viewGroup, "setClipToPadding", "(Z)V")
    static let getPaddingLeft = Java.method(view, "getPaddingLeft", "()I")
    static let getLayoutDirection = Java.method(view, "getLayoutDirection", "()I")
    static let getPaddingTop = Java.method(view, "getPaddingTop", "()I")
    static let getPaddingRight = Java.method(view, "getPaddingRight", "()I")
    static let setTranslationZ = Java.method(view, "setTranslationZ", "(F)V")
    static let setOutlineAmbientShadowColor = Java.method(view, "setOutlineAmbientShadowColor", "(I)V")
    static let setOutlineSpotShadowColor = Java.method(view, "setOutlineSpotShadowColor", "(I)V")
    static let getPaddingBottom = Java.method(view, "getPaddingBottom", "()I")
    static let setForeground = Java.method(view, "setForeground", "(Landroid/graphics/drawable/Drawable;)V")
    static let setLayoutDirection = Java.method(view, "setLayoutDirection", "(I)V")
    static let setClipToOutline = Java.method(view, "setClipToOutline", "(Z)V")
    static let invalidateOutline = Java.method(view, "invalidateOutline", "()V")
    static let invalidate = Java.method(view, "invalidate", "()V")
    static let setOnClickListener = Java.method(
        view, "setOnClickListener", "(Landroid/view/View$OnClickListener;)V")
    static let setOnLongClickListener = Java.method(
        view, "setOnLongClickListener", "(Landroid/view/View$OnLongClickListener;)V")
    static let requestLayout = Java.method(view, "requestLayout", "()V")
    static let measure = Java.method(view, "measure", "(II)V")
    static let layout = Java.method(view, "layout", "(IIII)V")
    static let performClick = Java.method(view, "performClick", "()Z")
    static let choreographer = Java.findClass("android/view/Choreographer")
    static let choreographerInstance = Java.staticMethod(
        choreographer, "getInstance", "()Landroid/view/Choreographer;")
    static let postFrameCallback = Java.method(
        choreographer, "postFrameCallback", "(Landroid/view/Choreographer$FrameCallback;)V")
    static let removeAllViews = Java.method(viewGroup, "removeAllViews", "()V")
    static let addView = Java.method(viewGroup, "addView", "(Landroid/view/View;II)V")
    static let addViewAt = Java.method(viewGroup, "addView", "(Landroid/view/View;I)V")
    static let removeView = Java.method(viewGroup, "removeView", "(Landroid/view/View;)V")
    static let bringToFront = Java.method(view, "bringToFront", "()V")
    static let setClipChildren = Java.method(viewGroup, "setClipChildren", "(Z)V")
    static let getParent = Java.method(view, "getParent", "()Landroid/view/ViewParent;")
    static let scrollTo = Java.method(view, "scrollTo", "(II)V")
    static let getScrollX = Java.method(view, "getScrollX", "()I")
    static let getScrollY = Java.method(view, "getScrollY", "()I")
    static let getLocationInWindow = Java.method(view, "getLocationInWindow", "([I)V")
    static let setOnScrollChangeListener = Java.method(
        view, "setOnScrollChangeListener", "(Landroid/view/View$OnScrollChangeListener;)V")
    static let setOnTouchListener = Java.method(view, "setOnTouchListener", "(Landroid/view/View$OnTouchListener;)V")
    static let setOnHoverListener = Java.method(view, "setOnHoverListener", "(Landroid/view/View$OnHoverListener;)V")
    static let setOnFocusChangeListener = Java.method(
        view, "setOnFocusChangeListener", "(Landroid/view/View$OnFocusChangeListener;)V")
    static let setVerticalScrollBarEnabled = Java.method(view, "setVerticalScrollBarEnabled", "(Z)V")
    static let setHorizontalScrollBarEnabled = Java.method(view, "setHorizontalScrollBarEnabled", "(Z)V")
    static let setScrollbarFadingEnabled = Java.method(view, "setScrollbarFadingEnabled", "(Z)V")
    static let getViewTreeObserver = Java.method(view, "getViewTreeObserver", "()Landroid/view/ViewTreeObserver;")
    static let viewTreeObserver = Java.findClass("android/view/ViewTreeObserver")

    // A transition over a change the next frame lays out: pages sliding as a stack's path changes.
    static let transitionManager = Java.findClass("android/transition/TransitionManager")
    static let beginDelayedTransition = Java.staticMethod(
        transitionManager, "beginDelayedTransition", "(Landroid/view/ViewGroup;Landroid/transition/Transition;)V")
    static let transitionSet = Java.findClass("android/transition/TransitionSet")
    static let newTransitionSet = Java.method(transitionSet, "<init>", "()V")
    static let addTransition = Java.method(
        transitionSet, "addTransition", "(Landroid/transition/Transition;)Landroid/transition/TransitionSet;")
    static let slide = Java.findClass("android/transition/Slide")
    static let newSlide = Java.method(slide, "<init>", "(I)V")
    static let setVisibilityMode = Java.method(slide, "setMode", "(I)V")
    static let setTransitionsInterpolator = Java.method(
        transitionSet, "setInterpolator", "(Landroid/animation/TimeInterpolator;)Landroid/transition/TransitionSet;")
    static let pathInterpolator = Java.findClass("android/view/animation/PathInterpolator")
    static let newPathInterpolator = Java.method(pathInterpolator, "<init>", "(FFFF)V")
    static let addOnGlobalLayoutListener = Java.method(
        viewTreeObserver, "addOnGlobalLayoutListener", "(Landroid/view/ViewTreeObserver$OnGlobalLayoutListener;)V")
    static let addOnScrollChangedListener = Java.method(
        viewTreeObserver, "addOnScrollChangedListener", "(Landroid/view/ViewTreeObserver$OnScrollChangedListener;)V")
    static let addOnGlobalFocusChangeListener = Java.method(
        viewTreeObserver, "addOnGlobalFocusChangeListener", "(Landroid/view/ViewTreeObserver$OnGlobalFocusChangeListener;)V")
    static let removeOnGlobalFocusChangeListener = Java.method(
        viewTreeObserver, "removeOnGlobalFocusChangeListener", "(Landroid/view/ViewTreeObserver$OnGlobalFocusChangeListener;)V")

    // MARK: - android.widget

    static let textView = Java.findClass("android/widget/TextView")
    static let newTextView = Java.method(textView, "<init>", "(Landroid/content/Context;)V")
    static let setText = Java.method(textView, "setText", "(Ljava/lang/CharSequence;)V")
    static let getText = Java.method(textView, "getText", "()Ljava/lang/CharSequence;")
    static let setTextSize = Java.method(textView, "setTextSize", "(IF)V")
    static let getTextSize = Java.method(textView, "getTextSize", "()F")
    static let setTextColor = Java.method(textView, "setTextColor", "(I)V")
    static let setTextIsSelectable = Java.method(textView, "setTextIsSelectable", "(Z)V")
    static let isTextSelectable = Java.method(textView, "isTextSelectable", "()Z")
    static let getTextColors = Java.method(textView, "getTextColors", "()Landroid/content/res/ColorStateList;")
    static let setTextColors = Java.method(
        textView, "setTextColor", "(Landroid/content/res/ColorStateList;)V")
    static let setTypeface = Java.method(textView, "setTypeface", "(Landroid/graphics/Typeface;I)V")
    static let setFontFeatureSettings = Java.method(textView, "setFontFeatureSettings", "(Ljava/lang/String;)V")
    static let typeface = Java.findClass("android/graphics/Typeface")
    static let createTypeface = Java.staticMethod(
        typeface, "create", "(Ljava/lang/String;I)Landroid/graphics/Typeface;")
    static let createWeightedTypeface = Java.staticMethod(
        typeface, "create", "(Landroid/graphics/Typeface;IZ)Landroid/graphics/Typeface;")
    static let setAllCaps = Java.method(textView, "setAllCaps", "(Z)V")

    static let setMaxLines = Java.method(textView, "setMaxLines", "(I)V")
    static let getPaint = Java.method(textView, "getPaint", "()Landroid/text/TextPaint;")
    static let getCompoundPaddingLeft = Java.method(textView, "getCompoundPaddingLeft", "()I")
    static let getCompoundPaddingRight = Java.method(textView, "getCompoundPaddingRight", "()I")
    static let getCompoundDrawablePadding = Java.method(textView, "getCompoundDrawablePadding", "()I")
    static let measureText = Java.method(Java.findClass("android/graphics/Paint"), "measureText", "(Ljava/lang/String;)F")
    static let getCompoundPaddingTop = Java.method(textView, "getCompoundPaddingTop", "()I")
    static let getCompoundPaddingBottom = Java.method(textView, "getCompoundPaddingBottom", "()I")
    static let getIncludeFontPadding = Java.method(textView, "getIncludeFontPadding", "()Z")
    static let paint = Java.findClass("android/graphics/Paint")
    static let getFontMetricsInt = Java.method(paint, "getFontMetricsInt", "()Landroid/graphics/Paint$FontMetricsInt;")
    static let fontMetricsInt = Java.findClass("android/graphics/Paint$FontMetricsInt")
    static let metricsTop = Java.field(fontMetricsInt, "top", "I")
    static let metricsBottom = Java.field(fontMetricsInt, "bottom", "I")
    static let metricsAscent = Java.field(fontMetricsInt, "ascent", "I")
    static let metricsDescent = Java.field(fontMetricsInt, "descent", "I")
    static let setEllipsize = Java.method(textView, "setEllipsize", "(Landroid/text/TextUtils$TruncateAt;)V")
    static let setHorizontallyScrolling = Java.method(textView, "setHorizontallyScrolling", "(Z)V")
    static let setGravity = Java.method(textView, "setGravity", "(I)V")
    static let getGravity = Java.method(textView, "getGravity", "()I")
    static let setLetterSpacing = Java.method(textView, "setLetterSpacing", "(F)V")
    static let setTextLocale = Java.method(textView, "setTextLocale", "(Ljava/util/Locale;)V")
    static let getTextLocale = Java.method(textView, "getTextLocale", "()Ljava/util/Locale;")
    static let setLineSpacing = Java.method(textView, "setLineSpacing", "(FF)V")
    static let getPaintFlags = Java.method(textView, "getPaintFlags", "()I")
    static let getLinkTextColors = Java.method(textView, "getLinkTextColors", "()Landroid/content/res/ColorStateList;")
    static let setPaintFlags = Java.method(textView, "setPaintFlags", "(I)V")
    static let truncateAt = Java.findClass("android/text/TextUtils$TruncateAt")

    static let setHint = Java.method(textView, "setHint", "(Ljava/lang/CharSequence;)V")
    static let setHintTextColor = Java.method(textView, "setHintTextColor", "(I)V")
    static let getHintTextColors = Java.method(
        textView, "getHintTextColors", "()Landroid/content/res/ColorStateList;")
    static let setHintTextColors = Java.method(
        textView, "setHintTextColor", "(Landroid/content/res/ColorStateList;)V")
    static let setInputType = Java.method(textView, "setInputType", "(I)V")
    static let setAutofillHints = Java.method(view, "setAutofillHints", "([Ljava/lang/String;)V")
    static let setKeyListener = Java.method(textView, "setKeyListener", "(Landroid/text/method/KeyListener;)V")
    static let setShowSoftInputOnFocus = Java.method(textView, "setShowSoftInputOnFocus", "(Z)V")
    static let setImeOptions = Java.method(textView, "setImeOptions", "(I)V")
    static let getSelectionStart = Java.method(textView, "getSelectionStart", "()I")
    static let getSelectionEnd = Java.method(textView, "getSelectionEnd", "()I")
    static let addTextChangedListener = Java.method(
        textView, "addTextChangedListener", "(Landroid/text/TextWatcher;)V")
    static let setOnEditorActionListener = Java.method(
        textView, "setOnEditorActionListener", "(Landroid/widget/TextView$OnEditorActionListener;)V")

    static let button = Java.findClass("android/widget/Button")
    static let newButton = Java.method(button, "<init>", "(Landroid/content/Context;)V")

    static let editText = Java.findClass("android/widget/EditText")
    static let textInput = Java.findClass("stateui/android/StateUITextInput")
    static let newTextInput = Java.method(textInput, "<init>", "(Landroid/content/Context;J)V")
    static let setSelection = Java.method(editText, "setSelection", "(II)V")
    static let getTextLayout = Java.method(textView, "getLayout", "()Landroid/text/Layout;")
    static let textLayout = Java.findClass("android/text/Layout")
    static let textLayoutHeight = Java.method(textLayout, "getHeight", "()I")

    static let compoundButton = Java.findClass("android/widget/CompoundButton")
    static let setChecked = Java.method(compoundButton, "setChecked", "(Z)V")
    static let isChecked = Java.method(compoundButton, "isChecked", "()Z")
    static let setOnCheckedChangeListener = Java.method(
        compoundButton, "setOnCheckedChangeListener", "(Landroid/widget/CompoundButton$OnCheckedChangeListener;)V")

    static let setButtonTintList = Java.method(
        compoundButton, "setButtonTintList", "(Landroid/content/res/ColorStateList;)V")
    static let getButtonTintList = Java.method(
        compoundButton, "getButtonTintList", "()Landroid/content/res/ColorStateList;")
    static let dialogs = Java.findClass("stateui/android/StateUIDialogs")
    static let clipboard = Java.findClass("stateui/android/StateUIClipboard")
    static let share = Java.findClass("stateui/android/StateUIShare")
    static let shareOffer = Java.staticMethod(share, "offer", "(Landroid/app/Activity;Ljava/lang/String;)Z")
    static let shareTaken = Java.staticMethod(share, "takeChosen", "(Landroid/app/Activity;)Z")
    static let clipboardWrite = Java.staticMethod(clipboard, "write", "(Landroid/content/Context;Ljava/lang/String;)Z")
    static let clipboardRead = Java.staticMethod(clipboard, "read", "(Landroid/content/Context;)Ljava/lang/String;")
    static let clipboardReadable = Java.staticMethod(clipboard, "readable", "(Landroid/content/Context;)Z")
    static let alert = Java.staticMethod(
        dialogs, "alert", "(Landroid/content/Context;JLjava/lang/String;Ljava/lang/String;Ljava/lang/String;)V")
    static let confirm = Java.staticMethod(
        dialogs, "confirm",
        "(Landroid/content/Context;JLjava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)V")
    static let chooseAction = Java.staticMethod(
        dialogs, "chooseAction", "(Landroid/content/Context;JLjava/lang/String;[Ljava/lang/String;Ljava/lang/String;)V")
    static let prompt = Java.staticMethod(
        dialogs, "prompt",
        "(Landroid/content/Context;JLjava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;IILjava/lang/String;)V")

    static let drags = Java.findClass("stateui/android/StateUIDrags")
    static let takeDrops = Java.staticMethod(drags, "take", "(Landroid/view/View;JZZZ)V")
    static let startPart = Java.staticMethod(drags, "startPart", "(Landroid/view/View;JFF)Z")
    static let startDrag = Java.staticMethod(drags, "start", "(Landroid/view/View;JLjava/lang/String;)Z")

    static let files = Java.findClass("stateui/android/StateUIFiles")
    static let openFiles = Java.staticMethod(files, "open", "(Landroid/content/Context;J[Ljava/lang/String;Z)V")
    static let saveFile = Java.staticMethod(
        files, "save", "(Landroid/content/Context;JLjava/lang/String;Ljava/lang/String;[B)V")
    static let replaceFile = Java.staticMethod(files, "replaceContents", "(Landroid/content/Context;JLjava/lang/String;[B)V")
    static let readFile = Java.staticMethod(files, "read", "(Landroid/content/Context;JLjava/lang/String;J)V")
    static let launch = Java.staticMethod(files, "launch", "(Landroid/content/Context;JLjava/lang/String;Z)V")

    static let requests = Java.findClass("stateui/android/StateUIRequests")
    static let sendRequest = Java.staticMethod(
        requests, "send", "(JLjava/lang/String;Ljava/lang/String;[Ljava/lang/String;[B)V")
    static let cancelRequest = Java.staticMethod(requests, "cancel", "(J)V")

    static let keptValues = Java.findClass("stateui/android/StateUIKeptValues")
    static let readKeptValues = Java.staticMethod(
        keptValues, "read", "(Landroid/content/Context;Ljava/lang/String;)Ljava/lang/String;")
    static let writeKeptValues = Java.staticMethod(
        keptValues, "write", "(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;)V")

    static let focus = Java.staticMethod(views, "focus", "(Landroid/view/View;Z)Z")
    static let endEditing = Java.staticMethod(views, "endEditing", "(Landroid/view/View;Landroid/view/View;)V")
    static let groundSidebar = Java.staticMethod(views, "groundSidebar", "(Landroid/view/View;ZZI)V")
    static let divideView = Java.staticMethod(views, "divide", "(Landroid/view/View;)I")
    static let groundPage = Java.staticMethod(views, "groundPage", "(Landroid/view/View;)V")
    static let groundInset = Java.staticMethod(views, "groundInset", "(Landroid/view/View;ZI)V")
    static let sheet = Java.staticMethod(
        views, "sheet", "(Landroid/content/Context;Landroid/view/View;II)Landroid/widget/FrameLayout;")
    static let sizeSheet = Java.staticMethod(views, "sizeSheet", "(Landroid/view/View;II)Z")
    static let groundSheet = Java.staticMethod(views, "groundSheet", "(Landroid/view/View;J)V")
    static let sheetColor = Java.staticMethod(views, "sheetColor", "(Landroid/view/View;)J")
    static let windowDp = Java.staticMethod(views, "windowDp", "(Landroid/content/Context;Z)I")
    static let rise = Java.staticMethod(views, "rise", "(Landroid/view/ViewGroup;Landroid/view/View;ZJ)V")
    static let separator = Java.staticMethod(views, "separator", "(Landroid/content/Context;)Landroid/view/View;")
    static let announceForAccessibility = Java.method(view, "announceForAccessibility", "(Ljava/lang/CharSequence;)V")

    static let dateField = Java.findClass("stateui/android/StateUIDateField")
    static let newDateField = Java.method(dateField, "<init>", "(Landroid/content/Context;JZ)V")
    static let setFieldDate = Java.method(dateField, "setDate", "(III)V")
    static let setFieldTime = Java.method(dateField, "setTime", "(III)V")
    static let setFieldRange = Java.method(dateField, "setRange", "([I[I)V")
    static let setFieldFormat = Java.method(dateField, "setFormat", "(Ljava/lang/String;)V")
    static let setFieldOpen = Java.method(dateField, "setOpen", "(Z)V")

    static let webView = Java.findClass("stateui/android/StateUIWebView")
    static let newWebView = Java.method(webView, "<init>", "(Landroid/content/Context;J)V")
    static let loadWeb = Java.method(webView, "load", "(Ljava/lang/String;)V")
    static let showWeb = Java.method(webView, "show", "(Ljava/lang/String;Ljava/lang/String;)V")
    static let setWebUserAgent = Java.method(webView, "setUserAgent", "(Ljava/lang/String;)V")
    static let webGoBack = Java.method(webView, "goBack", "()Z")
    static let webGoForward = Java.method(webView, "goForward", "()Z")
    static let webCanReload = Java.method(webView, "canReload", "()Z")
    static let webReload = Java.method(webView, "reload", "()V")
    static let watchWeb = Java.method(webView, "watch", "(Lstateui/android/StateUIListener;)V")
    static let webEvaluate = Java.method(webView, "evaluate", "(Ljava/lang/String;J)V")
    static let releaseWeb = Java.method(webView, "release", "()V")

    static let canvasView = Java.findClass("stateui/android/StateUICanvasView")
    static let newCanvasView = Java.method(canvasView, "<init>", "(Landroid/content/Context;JF)V")
    static let setDrawing = Java.method(canvasView, "setDrawing", "([I[F[Ljava/lang/String;)V")

    static let shapeView = Java.findClass("stateui/android/StateUIShapeView")
    static let newShapeView = Java.method(shapeView, "<init>", "(Landroid/content/Context;)V")
    static let setShapeGeometry = Java.method(shapeView, "setGeometry", "(I[FZ)V")
    static let setShapeCorners = Java.method(shapeView, "setCorners", "([F)V")
    static let setShapeFill = Java.method(shapeView, "setFill", "(I[I[F[F)V")
    static let setShapeStroke = Java.method(shapeView, "setStroke", "(IF[FFIIF)V")
    static let setShapePlacing = Java.method(shapeView, "setPlacing", "([F)V")
    static let shapeGeometryBounds = Java.method(shapeView, "geometryBounds", "()[F")

    static let picker = Java.findClass("stateui/android/StateUIPicker")
    static let newPicker = Java.method(picker, "<init>", "(Landroid/content/Context;J)V")
    static let choices = Java.findClass("stateui/android/StateUIChoices")
    static let newChoices = Java.method(choices, "<init>", "(Landroid/content/Context;JZ)V")
    static let segmentWidths = Java.method(choices, "segmentWidths", "()[I")
    static let standInARow = Java.method(choices, "standInARow", "(Z)V")
    static let choosing = Java.findClass("stateui/android/StateUIChoosing")
    static let setOptions = Java.method(
        choosing, "setOptions",
        "([Ljava/lang/String;[Ljava/lang/String;[Landroid/graphics/Bitmap;[ILjava/lang/String;IZ)V")
    static let setPickerLook = Java.method(
        choosing, "setLook", "(FIILandroid/graphics/Typeface;Ljava/lang/String;I)V")
    static let openList = Java.method(picker, "openList", "()V")
    static let setBackgroundTintList = Java.method(
        view, "setBackgroundTintList", "(Landroid/content/res/ColorStateList;)V")
    static let getBackgroundTintList = Java.method(
        view, "getBackgroundTintList", "()Landroid/content/res/ColorStateList;")

    static let checkBox = Java.findClass("android/widget/CheckBox")
    static let newCheckBox = Java.method(checkBox, "<init>", "(Landroid/content/Context;)V")

    static let toggleButton = Java.findClass("android/widget/ToggleButton")
    static let newToggleButton = Java.method(toggleButton, "<init>", "(Landroid/content/Context;)V")
    static let setTextOn = Java.method(toggleButton, "setTextOn", "(Ljava/lang/CharSequence;)V")
    static let setTextOff = Java.method(toggleButton, "setTextOff", "(Ljava/lang/CharSequence;)V")

    static let switchView = Java.findClass("android/widget/Switch")
    static let newSwitch = Java.method(switchView, "<init>", "(Landroid/content/Context;)V")
    static let getSwitchPadding = Java.method(switchView, "getSwitchPadding", "()I")

    static let progressBar = Java.findClass("android/widget/ProgressBar")
    static let newProgressBar = Java.method(progressBar, "<init>", "(Landroid/content/Context;)V")
    static let newStyledProgressBar = Java.method(
        progressBar, "<init>", "(Landroid/content/Context;Landroid/util/AttributeSet;I)V")
    static let setIndeterminate = Java.method(progressBar, "setIndeterminate", "(Z)V")
    static let setIndeterminateTintList = Java.method(
        progressBar, "setIndeterminateTintList", "(Landroid/content/res/ColorStateList;)V")
    static let getIndeterminateTintList = Java.method(
        progressBar, "getIndeterminateTintList", "()Landroid/content/res/ColorStateList;")
    static let setMax = Java.method(progressBar, "setMax", "(I)V")
    static let setProgress = Java.method(progressBar, "setProgress", "(IZ)V")
    static let getProgress = Java.method(progressBar, "getProgress", "()I")
    static let setProgressTintList = Java.method(
        progressBar, "setProgressTintList", "(Landroid/content/res/ColorStateList;)V")
    static let getProgressTintList = Java.method(
        progressBar, "getProgressTintList", "()Landroid/content/res/ColorStateList;")

    static let seekBar = Java.findClass("android/widget/SeekBar")
    static let newSeekBar = Java.method(seekBar, "<init>", "(Landroid/content/Context;)V")
    static let setOnSeekBarChangeListener = Java.method(
        seekBar, "setOnSeekBarChangeListener", "(Landroid/widget/SeekBar$OnSeekBarChangeListener;)V")
    static let setKeyProgressIncrement = Java.method(seekBar, "setKeyProgressIncrement", "(I)V")
    static let setThumbTintList = Java.method(
        seekBar, "setThumbTintList", "(Landroid/content/res/ColorStateList;)V")
    static let getThumbTintList = Java.method(
        seekBar, "getThumbTintList", "()Landroid/content/res/ColorStateList;")

    static let scrollView = Java.findClass("android/widget/ScrollView")
    static let newScrollView = Java.method(scrollView, "<init>", "(Landroid/content/Context;)V")
    static let setFillViewport = Java.method(scrollView, "setFillViewport", "(Z)V")
    static let horizontalScrollView = Java.findClass("android/widget/HorizontalScrollView")
    static let newHorizontalScrollView = Java.method(horizontalScrollView, "<init>", "(Landroid/content/Context;)V")
    static let setHorizontalFillViewport = Java.method(horizontalScrollView, "setFillViewport", "(Z)V")

    static let imageView = Java.findClass("android/widget/ImageView")
    static let newImageView = Java.method(imageView, "<init>", "(Landroid/content/Context;)V")
    static let setImageBitmap = Java.method(imageView, "setImageBitmap", "(Landroid/graphics/Bitmap;)V")
    static let setImageDrawable = Java.method(imageView, "setImageDrawable", "(Landroid/graphics/drawable/Drawable;)V")
    static let bitmapDrawable = Java.findClass("android/graphics/drawable/BitmapDrawable")
    static let setTargetDensity = Java.method(bitmapDrawable, "setTargetDensity", "(I)V")
    static let setBitmapTintList = Java.method(bitmapDrawable, "setTintList", "(Landroid/content/res/ColorStateList;)V")
    static let setScaleType = Java.method(imageView, "setScaleType", "(Landroid/widget/ImageView$ScaleType;)V")
    static let setCropToPadding = Java.method(imageView, "setCropToPadding", "(Z)V")
    static let scaleType = Java.findClass("android/widget/ImageView$ScaleType")

    // MARK: - android.graphics

    static let bitmap = Java.findClass("android/graphics/Bitmap")
    static let bitmapWidth = Java.method(bitmap, "getWidth", "()I")
    static let bitmapHeight = Java.method(bitmap, "getHeight", "()I")
    static let setBitmapDensity = Java.method(bitmap, "setDensity", "(I)V")
    static let pictures = Java.findClass("stateui/android/StateUIPictures")
    static let pictureSize = Java.staticMethod(
        pictures, "size", "(Landroid/content/res/AssetManager;Ljava/lang/String;[B)[I")
    static let readPicture = Java.staticMethod(
        pictures, "read", "(Landroid/content/res/AssetManager;Ljava/lang/String;[BIII)Landroid/graphics/Bitmap;")
    static let readPictureLater = Java.staticMethod(
        pictures, "readLater", "(JLandroid/content/res/AssetManager;Ljava/lang/String;[BIII)V")
    static let animatedPicture = Java.staticMethod(
        pictures, "animated",
        "(Landroid/content/res/AssetManager;Ljava/lang/String;)Landroid/graphics/drawable/AnimatedImageDrawable;")
    static let animatedDrawable = Java.findClass("android/graphics/drawable/AnimatedImageDrawable")
    static let startFrames = Java.method(animatedDrawable, "start", "()V")
    static let stopFrames = Java.method(animatedDrawable, "stop", "()V")
    static let framesRunning = Java.method(animatedDrawable, "isRunning", "()Z")

    static let linearLayout = Java.findClass("android/widget/LinearLayout")
    static let newLinearLayout = Java.method(linearLayout, "<init>", "(Landroid/content/Context;)V")
    static let stepper = Java.findClass("stateui/android/StateUIStepper")
    static let newStepper = Java.method(stepper, "<init>", "(Landroid/content/Context;)V")
    static let watchStepper = Java.method(stepper, "watch", "(Lstateui/android/StateUIListener;)V")
    static let watchBar = Java.method(bar, "watch", "(Lstateui/android/StateUIListener;)V")
    static let setMinWidth = Java.method(textView, "setMinWidth", "(I)V")
    static let setMinimumWidth = Java.method(view, "setMinimumWidth", "(I)V")
    static let setMinHeight = Java.method(textView, "setMinHeight", "(I)V")
    static let setMinimumHeight = Java.method(view, "setMinimumHeight", "(I)V")
    static let setClickable = Java.method(view, "setClickable", "(Z)V")
    static let setFocusable = Java.method(view, "setFocusable", "(Z)V")
    static let isLongClickable = Java.method(view, "isLongClickable", "()Z")
    static let getImportantForAccessibility = Java.method(view, "getImportantForAccessibility", "()I")
    static let setLongClickable = Java.method(view, "setLongClickable", "(Z)V")
    static let setOnCreateContextMenuListener = Java.method(
        view, "setOnCreateContextMenuListener", "(Landroid/view/View$OnCreateContextMenuListener;)V")

    // MARK: - android.text

    static let spannableString = Java.findClass("android/text/SpannableString")
    static let newSpannableString = Java.method(spannableString, "<init>", "(Ljava/lang/CharSequence;)V")
    static let setSpan = Java.method(spannableString, "setSpan", "(Ljava/lang/Object;III)V")
    static let foregroundSpan = Java.findClass("android/text/style/ForegroundColorSpan")
    static let newForegroundSpan = Java.method(foregroundSpan, "<init>", "(I)V")
    static let backgroundSpan = Java.findClass("android/text/style/BackgroundColorSpan")
    static let newBackgroundSpan = Java.method(backgroundSpan, "<init>", "(I)V")
    static let sizeSpan = Java.findClass("android/text/style/AbsoluteSizeSpan")
    static let newSizeSpan = Java.method(sizeSpan, "<init>", "(IZ)V")
    static let styleSpan = Java.findClass("android/text/style/StyleSpan")
    static let newStyleSpan = Java.method(styleSpan, "<init>", "(I)V")
    static let typefaceSpan = Java.findClass("android/text/style/TypefaceSpan")
    static let newTypefaceSpan = Java.method(typefaceSpan, "<init>", "(Landroid/graphics/Typeface;)V")
    static let digitsSpan = Java.findClass("stateui/android/StateUIDigitsSpan")
    static let newDigitsSpan = Java.method(digitsSpan, "<init>", "()V")
    static let underlineSpan = Java.findClass("android/text/style/UnderlineSpan")
    static let newUnderlineSpan = Java.method(underlineSpan, "<init>", "()V")
    static let strikethroughSpan = Java.findClass("android/text/style/StrikethroughSpan")
    static let newStrikethroughSpan = Java.method(strikethroughSpan, "<init>", "()V")

    // MARK: - android.content

    static let contextClass = Java.findClass("android/content/Context")
    static let getResources = Java.method(contextClass, "getResources", "()Landroid/content/res/Resources;")
    static let getClassLoader = Java.method(contextClass, "getClassLoader", "()Ljava/lang/ClassLoader;")
    static let getApplicationContext = Java.method(
        contextClass, "getApplicationContext", "()Landroid/content/Context;")
    static let resources = Java.findClass("android/content/res/Resources")
    static let getDisplayMetrics = Java.method(resources, "getDisplayMetrics", "()Landroid/util/DisplayMetrics;")
    static let typedValue = Java.findClass("android/util/TypedValue")
    static let applyDimension = Java.staticMethod(typedValue, "applyDimension", "(IFLandroid/util/DisplayMetrics;)F")
    static let getAssets = Java.method(contextClass, "getAssets", "()Landroid/content/res/AssetManager;")
    static let assetManager = Java.findClass("android/content/res/AssetManager")
    static let listAssets = Java.method(assetManager, "list", "(Ljava/lang/String;)[Ljava/lang/String;")

    // MARK: - android.animation

    static let valueAnimator = Java.findClass("android/animation/ValueAnimator")
    static let areAnimatorsEnabled = Java.staticMethod(valueAnimator, "areAnimatorsEnabled", "()Z")

    // MARK: - android.content.res

    static let colorStateList = Java.findClass("android/content/res/ColorStateList")
    static let colorStateListOf = Java.staticMethod(
        colorStateList, "valueOf", "(I)Landroid/content/res/ColorStateList;")
    static let getDefaultColor = Java.method(colorStateList, "getDefaultColor", "()I")

    // MARK: - java.lang

    static let object = Java.findClass("java/lang/Object")
    static let string = Java.findClass("java/lang/String")
    static let toString = Java.method(object, "toString", "()Ljava/lang/String;")

    // MARK: - java.util

    static let locale = Java.findClass("java/util/Locale")
    static let localeForLanguageTag = Java.staticMethod(locale, "forLanguageTag", "(Ljava/lang/String;)Ljava/util/Locale;")
    static let defaultLocale = Java.staticMethod(locale, "getDefault", "()Ljava/util/Locale;")
    static let toLanguageTag = Java.method(locale, "toLanguageTag", "()Ljava/lang/String;")

    // MARK: - The host's own classes

    static let viewGroupHost = Java.findClass("stateui/android/StateUIViewGroup")
    static let splitDivider = Java.findClass("stateui/android/StateUISplitDivider")
    static let newSplitDivider = Java.method(splitDivider, "<init>", "(Landroid/content/Context;J)V")
    static let setDividerRange = Java.method(splitDivider, "setRange", "(ZZZDDD)V")
    static let newViewGroupHost = Java.method(
        viewGroupHost, "<init>", "(Landroid/content/Context;J)V")
    static let setChildren = Java.method(viewGroupHost, "setChildren", "([Landroid/view/View;)V")
    static let setIgnoresInput = Java.staticMethod(viewGroupHost, "setIgnoresInput", "(Landroid/view/View;Z)V")
    static let setLetsInputThrough = Java.method(viewGroupHost, "setLetsInputThrough", "(Z)V")
    static let watchLayout = Java.method(viewGroupHost, "watch", "(Lstateui/android/StateUIListener;Z)V")

    static let itemCell = Java.findClass("stateui/android/StateUIItemCell")
    static let newItemCell = Java.method(itemCell, "<init>", "(Landroid/content/Context;JZI)V")

    static let popover = Java.findClass("stateui/android/StateUIPopover")
    static let newPopover = Java.method(popover, "<init>", "(Landroid/view/View;J)V")
    static let showPopover = Java.method(popover, "show", "(Landroid/view/View;)V")
    static let closePopover = Java.method(popover, "close", "()V")
    static let dismissPopover = Java.method(popover, "dismiss", "()V")
    static let isPopoverShowing = Java.method(popover, "isShowing", "()Z")

    static let refresh = Java.findClass("stateui/android/StateUIRefresh")
    static let newRefresh = Java.method(refresh, "<init>", "(Landroid/content/Context;J)V")
    static let setRefreshing = Java.method(refresh, "setRefreshing", "(Z)V")
    static let isRefreshing = Java.method(refresh, "isRefreshing", "()Z")
    static let refreshPulled = Java.method(refresh, "pulled", "()V")
    static let itemsView = Java.findClass("stateui/android/StateUIItemsView")
    static let newItemsView = Java.method(itemsView, "<init>", "(Landroid/content/Context;J)V")
    static let setItemsEntries = Java.method(itemsView, "setEntries", "([Ljava/lang/String;[I[I[I[I[IZ)V")
    static let setItemsPlacement = Java.method(itemsView, "setPlacement", "(II[I[I)V")
    static let setItemsSelection = Java.method(itemsView, "setSelection", "([Ljava/lang/String;IZ)V")
    static let scrollToItem = Java.method(itemsView, "scrollToItem", "(Ljava/lang/String;IZ)V")
    static let standItem = Java.method(itemsView, "standItem", "(Ljava/lang/String;I)V")
    static let standItemAgain = Java.method(itemsView, "standAgain", "(Ljava/lang/String;I)V")
    static let standItemsStill = Java.method(itemsView, "standStill", "()V")
    static let releaseItems = Java.method(itemsView, "release", "()V")
    static let scrollItemsAlong = Java.method(itemsView, "scrollAlong", "(I)V")
    static let itemsScrolled = Java.method(itemsView, "scrolled", "()I")
    static let itemsReach = Java.method(itemsView, "reach", "()I")
    static let itemsPad = Java.method(itemsView, "pad", "(IIII)V")
    static let itemsSelected = Java.method(itemsView, "selected", "()[Ljava/lang/String;")
    static let itemsMode = Java.method(itemsView, "mode", "()I")

    static let frameCallback = Java.findClass("stateui/android/StateUIFrameCallback")
    static let newFrameCallback = Java.method(frameCallback, "<init>", "()V")

    static let drawing = Java.findClass("stateui/android/StateUIDrawing")
    static let followDrawing = Java.staticMethod(drawing, "follow", "(Landroid/view/View;)V")

    static let listener = Java.findClass("stateui/android/StateUIListener")
    static let newListener = Java.method(listener, "<init>", "(J)V")
    static let takeDownX = Java.method(listener, "takeDownX", "()F")
    static let heldX = Java.method(listener, "heldX", "()F")
    static let heldY = Java.method(listener, "heldY", "()F")
    static let setGestures = Java.method(listener, "setGestures", "(Landroid/view/View;FZZZZZZZZ)V")

    static let viewConfiguration = Java.findClass("android/view/ViewConfiguration")
    static let viewConfigurationOf = Java.staticMethod(
        viewConfiguration, "get", "(Landroid/content/Context;)Landroid/view/ViewConfiguration;")
    static let scaledTouchSlop = Java.method(viewConfiguration, "getScaledTouchSlop", "()I")
    static let scaledDoubleTapSlop = Java.method(viewConfiguration, "getScaledDoubleTapSlop", "()I")
    static let doubleTapTimeout = Java.staticMethod(viewConfiguration, "getDoubleTapTimeout", "()I")

    static let environment = Java.findClass("stateui/android/StateUIEnvironment")
    static let clock = Java.staticMethod(environment, "clock", "()[I")
    static let utcOffset = Java.staticMethod(environment, "utcOffset", "(Ljava/lang/String;III)I")
    static let utcOffsetAt = Java.staticMethod(environment, "utcOffsetAt", "(J)I")
    static let hideKeyboard = Java.staticMethod(environment, "hideKeyboard", "(Landroid/view/View;)Z")
    static let useNightMode = Java.staticMethod(environment, "useNightMode", "(Landroid/content/Context;I)V")
    static let accent = Java.staticMethod(environment, "accent", "(Landroid/content/Context;)I")
    static let words = Java.staticMethod(environment, "words", "(Landroid/content/Context;)I")
    static let setWindowBackground = Java.staticMethod(
        environment, "windowBackground", "(Landroid/content/Context;IZ)V")
    static let setWindowTitle = Java.staticMethod(
        environment, "title", "(Landroid/content/Context;Ljava/lang/String;)V")
    static let deviceFacts = Java.staticMethod(environment, "device", "(Landroid/content/Context;)[Ljava/lang/String;")
    static let displayFacts = Java.staticMethod(environment, "display", "(Landroid/app/Activity;)[F")
    static let density = Java.staticMethod(environment, "density", "(Landroid/content/Context;)F")
    static let applicationFacts = Java.staticMethod(
        environment, "application", "(Landroid/content/Context;)[Ljava/lang/String;")
    static let localeFacts = Java.staticMethod(environment, "locale", "(Landroid/content/Context;)[Ljava/lang/String;")
    static let batteryFacts = Java.staticMethod(environment, "battery", "(Landroid/content/Context;)[F")
    static let connectivityFacts = Java.staticMethod(environment, "connectivity", "(Landroid/content/Context;)[I")
    static let accessibilityFacts = Java.staticMethod(environment, "accessibility", "(Landroid/content/Context;)[F")

    static let bar = Java.findClass("stateui/android/StateUIBar")
    static let newBar = Java.method(bar, "<init>", "(Landroid/content/Context;JI)V")
    static let showBar = Java.method(bar, "show", "(Ljava/lang/String;I)V")
    static let setBarNavigation = Java.method(bar, "setNavigation", "(IILjava/lang/String;)V")
    static let collapseSearch = Java.method(bar, "collapseActionView", "()V")
    static let revealSearch = Java.method(bar, "revealSearch", "()Z")
    static let setBarSearch = Java.method(bar, "setSearch", "(Landroid/view/View;Ljava/lang/String;)V")
    static let setBarMark = Java.method(bar, "setMark", "(Landroid/graphics/Bitmap;)V")
    static let setBarAfterNavigation = Java.method(bar, "setAfterNavigation", "(IILjava/lang/String;)V")
    static let setBarEndToggle = Java.method(bar, "setEndToggle", "(ILjava/lang/String;)V")
    static let setBarActions = Java.method(
        bar, "setActions", "([I[Ljava/lang/String;[Landroid/graphics/Bitmap;[I)V")

    static let menus = Java.findClass("stateui/android/StateUIMenus")
    static let fillMenu = Java.staticMethod(
        menus, "fill",
        "(Landroid/content/Context;Landroid/view/Menu;J[I[Ljava/lang/String;[Landroid/graphics/Bitmap;I[I)V")
    static let popUpMenu = Java.staticMethod(menus, "popUp", "(Landroid/view/View;)Landroid/widget/PopupMenu;")
    static let popupMenu = Java.findClass("android/widget/PopupMenu")
    static let popupMenuItems = Java.method(popupMenu, "getMenu", "()Landroid/view/Menu;")
    static let showPopupMenu = Java.method(popupMenu, "show", "()V")

    static let androidActivity = Java.findClass("android/app/Activity")
    static let closeContextMenu = Java.method(androidActivity, "closeContextMenu", "()V")
    static let activity = Java.findClass("stateui/android/StateUIActivity")
    static let setHandlesBack = Java.method(activity, "setHandlesBack", "(Z)V")
    static let finish = Java.method(activity, "finish", "()V")

    static let views = Java.findClass("stateui/android/StateUIViews")
    static let statusWords = Java.staticMethod(views, "statusWords", "(Landroid/content/Context;I)V")
    static let measureView = Java.staticMethod(views, "measure", "(Landroid/view/View;II)J")
    static let placeView = Java.staticMethod(views, "place", "(Landroid/view/View;IIII)V")
    static let pressable = Java.staticMethod(
        views, "pressable",
        "(Landroid/content/Context;Lstateui/android/StateUIShapeDrawable;Landroid/graphics/drawable/Drawable;)Landroid/graphics/drawable/Drawable;")
    static let setAccessibility = Java.staticMethod(
        views, "setAccessibility",
        "(Landroid/view/View;JLjava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;"
            + "[Ljava/lang/String;Ljava/lang/String;ZZI)V")
    static let textColors = Java.staticMethod(
        views, "textColors", "(Landroid/content/Context;I)Landroid/content/res/ColorStateList;")
    static let coloredBackground = Java.staticMethod(
        views, "coloredBackground", "(Landroid/content/Context;)Landroid/graphics/drawable/Drawable;")
    static let coloredWords = Java.staticMethod(
        views, "coloredWords", "(Landroid/content/Context;)Landroid/content/res/ColorStateList;")
    static let errorWords = Java.staticMethod(
        views, "errorWords", "(Landroid/content/Context;)Landroid/content/res/ColorStateList;")
    static let primaryWords = Java.staticMethod(
        views, "primaryWords", "(Landroid/content/Context;)Landroid/content/res/ColorStateList;")
    static let setIcon = Java.staticMethod(
        views, "setIcon", "(Landroid/widget/TextView;Landroid/graphics/Bitmap;IIIIIILjava/lang/String;ZIIII)V")
    static let iconMask = Java.staticMethod(
        views, "icon", "(Landroid/content/Context;Ljava/lang/String;I)Landroid/graphics/Bitmap;")
    static let pictureDrawable = Java.staticMethod(
        views, "picture", "(Landroid/content/Context;Landroid/graphics/Bitmap;)Landroid/graphics/drawable/BitmapDrawable;")
    static let outsetDrawable = Java.staticMethod(
        views, "outset", "(Landroid/graphics/drawable/Drawable;I)Landroid/graphics/drawable/Drawable;")
    static let transformView = Java.staticMethod(views, "transform", "(Landroid/view/View;FFFFFFFFF)V")
    static let slideView = Java.staticMethod(views, "slide", "(Landroid/view/View;FFJI)V")

    static let tabs = Java.findClass("stateui/android/StateUITabs")
    static let newTabs = Java.method(tabs, "<init>", "(Landroid/content/Context;JZ)V")
    static let setTabColors = Java.method(tabs, "setColors", "(III)V")
    static let setSelectedTabColor = Java.method(tabs, "setSelectedColor", "(I)V")
    static let setDrawingOrder = Java.method(viewGroupHost, "setDrawingOrder", "([I)V")

    static let shapeDrawable = Java.findClass("stateui/android/StateUIShapeDrawable")
    static let newShapeDrawable = Java.method(shapeDrawable, "<init>", "()V")
    static let setShape = Java.method(shapeDrawable, "setShape", "(I[F)V")
    static let setFill = Java.method(shapeDrawable, "setFill", "(I[I[F[F)V")
    static let setStroke = Java.method(shapeDrawable, "setStroke", "(IF)V")
}

/// The constants of Android's views the host passes.
enum AndroidViewConstants {
    /// `View.VISIBLE`.
    static let visible: Int32 = 0

    /// `View.INVISIBLE`: not drawn, its room kept.
    static let invisible: Int32 = 4

    /// `View.GONE`.
    static let gone: Int32 = 8

    /// `InputType.TYPE_CLASS_TEXT`, its variation that hides what is typed, and its flag for several lines.
    static let textInput: Int32 = 0x1
    static let passwordInput: Int32 = 0x80
    static let multiLineInput: Int32 = 0x20000

    /// `InputType`'s text variations for an address and a link, and its text flags: capitals at each sentence,
    /// correction as the user types, and no suggestions.
    static let emailInput: Int32 = 0x20
    static let linkInput: Int32 = 0x10
    static let sentenceCapitals: Int32 = 0x4000
    static let autoCorrect: Int32 = 0x8000
    static let noSuggestions: Int32 = 0x80000

    /// `InputType.TYPE_CLASS_NUMBER` with its decimal flag and its hidden variation, and `TYPE_CLASS_PHONE`.
    static let numberInput: Int32 = 0x2
    static let decimalNumber: Int32 = 0x2000
    static let hiddenNumber: Int32 = 0x10
    static let phoneInput: Int32 = 0x3


    /// `TypedValue.COMPLEX_UNIT_PX`, `COMPLEX_UNIT_DIP` and `COMPLEX_UNIT_SP`: a text size in pixels, in points the
    /// user's font scale leaves, and in points it applies to.
    static let pixels: Int32 = 0
    static let independentPixels: Int32 = 1
    static let scaledPixels: Int32 = 2

    /// `MeasureSpec.UNSPECIFIED`, `EXACTLY` and `AT_MOST`, in the spec's two top bits.
    static let unspecified: Int32 = 0
    static let exactly: Int32 = 0x4000_0000
    static let atMost: Int32 = Int32(bitPattern: 0x8000_0000)
    static let modes: Int32 = Int32(bitPattern: 0xC000_0000)

    /// The spec's mode and size.
    static func mode(_ spec: Int32) -> Int32 { spec & Int32(bitPattern: 0xC000_0000) }
    static func size(_ spec: Int32) -> Int32 { spec & 0x3FFF_FFFF }

    /// A spec of `mode` and `size`.
    static func spec(_ mode: Int32, _ size: Int32) -> Int32 {
        mode | (size >= 0 && size <= 0x3FFF_FFFF ? size : 0)
    }

    /// `spec` where it is exact, else unspecified: a plain view takes all the room a spec offers at most, so one
    /// that asks for none is offered none.
    static func exactOnly(_ spec: Int32) -> Int32 { mode(spec) == exactly ? spec : unspecified }

    /// `Gravity`'s bits across - `START`, `CENTER_HORIZONTAL`, `END`.
    static func gravity(across alignment: TextAlignment) -> Int32 {
        switch alignment {
        case .start: 0x0080_0003
        case .center: 0x01
        case .end: 0x0080_0005
        }
    }

    /// `Gravity.RELATIVE_HORIZONTAL_GRAVITY_MASK`: every bit across.
    static let acrossGravity: Int32 = 0x0080_0007

    /// `Gravity`'s bits down - `TOP`, `CENTER_VERTICAL`, `BOTTOM`.
    static func gravity(down alignment: VerticalTextAlignment) -> Int32 {
        switch alignment {
        case .top: 0x30
        case .center: 0x10
        case .bottom: 0x50
        }
    }
}
