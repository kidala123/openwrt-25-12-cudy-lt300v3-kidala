#!/bin/sh
# white:signal1..3 = LTE RSRP (AT+CESQ): any / >=-105 / >=-90 dBm, all off = no signal
R=$(sms_tool -d /dev/ttyUSB2 at 'AT+CESQ' | awk -F, '/^\+CESQ/ {print $6+0}')
N=0
[ "$R" -lt 255 ] 2>/dev/null && { N=1; [ "$R" -ge 36 ] && N=2; [ "$R" -ge 51 ] && N=3; }
for i in 1 2 3; do
	L=/sys/class/leds/white:signal$i
	echo none > $L/trigger
	[ $i -le $N ] && echo 1 > $L/brightness || echo 0 > $L/brightness
done
