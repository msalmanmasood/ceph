#set -vex
#!/bin/bash
#bash <script-name> "<osd-numbers-with-spaces>" "/dev/<journaling-disk>" | tee /tmp/replace_journaling_dsk.out
osds=$1
journal_disk=$2
partno=0
echo "pre-execution state of this OSD node" ; sleep 3
lsblk
ceph-disk list
fdisk -l $journal_disk

# Prompt the user
echo "Are you sure you want to continue - This process will zap the replaced journaldisk /dev/$journal_disk and recreate necessary partitions for the CEPH OSDs $osds... Press 'y' to continue or any other key to exit."

# Read user input
read -n 1 -s user_input  # -n 1 reads a single character, -s hides input

# Check if the input is 'y' or 'Y'
if [[ "$user_input" == "y" || "$user_input" == "Y" ]]; then
    echo -e "\nYou chose to continue."
echo "Zapping $journal_disk..."
sgdisk --zap-all $journal_disk
# Loop from 1 to 5
for osd_id in $osds; do
  echo "Stopping service ceph-osd@$osd_id"
  systemctl stop ceph-osd@$osd_id
  sleep 1
  partno=$[partno+1]
  jouurnal_uuid=$(cat /var/lib/ceph/osd/ceph-$osd_id/journal_uuid)
  sgdisk --new=$partno:0:+20480M --change-name=$partno:'ceph journal' --partition-guid=$partno:$jouurnal_uuid --typecode=$partno:45b0969e-9b03-4f30-b4c6-b4b80ceff106 --mbrtogpt -- $journal_disk
for i in {1..5}
do
    # Generate dots equal to the count (i)
    dots=$(printf '.%.0s' $(seq 1 $i))

    # Print the count and the dots, overwriting the line
    echo -ne "Creating partition# $partno $dots\r"

    # Sleep for 1 second before continuing
    sleep 1
done

# Move to a new line after the loop finishes
echo
partprobe $journal_disk
sleep 1
ceph-osd --mkjournal -i $osd_id
#systemctl start ceph-osd@$osd_id

echo -e ">===========================xxxxx==============xxx==============xx================x===========================================================================================================<\n"
done

echo "post-execution state of this OSD node >" ; sleep 1
lsblk
ceph-disk list
fdisk -l $journal_disk

else
    echo -e "\nExiting..."
    exit 1
fi
