# google_mlkit_text_recognition references optional script-specific recognizers that
# RiderBiz does not include (only the default Latin model is used). Without these rules
# the release build fails in R8 with "Missing class ...TextRecognizerOptions".
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
