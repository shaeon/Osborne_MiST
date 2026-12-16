# Genera build_id.v con la fecha de compilación
set buildDate [clock format [clock seconds] -format %y%m%d]
set f [open "build_id.v" "w"]
puts $f "`define BUILD_DATE \"$buildDate\""
puts $f "`define BUILD_VERSION \"poseidon\""
close $f
post_message "build_id.v: poseidon $buildDate"
