# Install the surface kernel on top of a CLEAN install of Tumbleweed
# v2.0.1 redesigned, greatly improved, compare to the main version. Fully tested. 

if [[ "$(dmidecode -s system-family)" == *"Surface"* ]]; then

	# Install Surface kernel, including iptsd
	
	REPO_URL="https://download.opensuse.org/repositories/home:/twaggs:/linux-surface/openSUSE_Tumbleweed/"
	REPO_ALIAS="linux-surface"
	
	zypper --non-interactive --gpg-auto-import-keys addrepo --gpgcheck --refresh --priority 60 "$REPO_URL" "$REPO_ALIAS"
	zypper --non-interactive --gpg-auto-import-keys refresh "$REPO_ALIAS"

	OLD_KERNEL=$(rpm -q kernel-default)
	echo "==> Swapping $OLD_KERNEL for Surface kernel (+ iptsd)..."

	zypper --non-interactive install --from "$REPO_ALIAS" --oldpackage --allow-vendor-change -- kernel-default iptsd "-$OLD_KERNEL"

	echo "==> Updating systemd-boot entry title..."
	KVER=$(ls /lib/modules)
	sed -i "/^title / { /Snapper:/! { /(Surface/! s/$/ (Surface ${KVER%-default})/ } }" /boot/efi/loader/entries/*"$KVER"*.conf

	# Certificate Surface kernel has to be installed

	# On a clean install of Tumbleweed there is no mokutil
	zypper --quiet --non-interactive install mokutil

	# twaggs should have created this KeyFile
	KeyFile="/etc/uefi/certs/CAE170D1.crt"
		
	# Verify that the key file actually exists
	if [ ! -f "$KeyFile" ]; then
		echo "Error: Key file '$KeyFile' not found."
		Error=1
		
	else

		echo "Checking the status of the Secure Boot key..."

		# Force English locale output to guarantee predictable pattern matching
		OUTPUT=$(LC_ALL=C mokutil --test-key "$KeyFile" 2>&1)
		Status=$?

		case $Status in
			0)
				# Situation A: Key is already stored manually in the UEFI MOK NVRAM list
				echo "[OK] Key is already enrolled in the UEFI MOK list."
				;;
				
			1)
				# Situation B: Key is still unknown, enrollment is required
				echo "[ACTION] Key is not enrolled yet. Initiating import using the root password..."
				
				# Staging automated import using the current root password
				if mokutil --import "$KeyFile" --root-pw; then
					echo -e "\033[0;32mThe key has been prepared for the next reboot.\033[0m"
					echo ""
					echo -e "\033[0;33mSteps at the next reboot:\033[0m"
					echo "1. Reboot the Surface."
					echo "2. In the blue window (MokManager), choose: 'Enroll MOK'."
					echo "3. Choose 'Continue' and then 'Yes'."
					echo "4. Fill in the current Linux ROOT-password."
					echo "5. Choose 'Reboot'."
					echo
				else
					echo "The mokutil import command failed."
					Error=1
				fi
				;;
				
			255)
				# Situation C: Key is inherently trusted by the running kernel compilation
				if echo "$OUTPUT" | grep -q "already in the built-in trusted keyring"; then
					echo "Key is already in the built-in trusted keyring of the active kernel."
					echo "No additional UEFI MOK enrollment is required for this Surface kernel."
				else
					echo "ERROR Critical mokutil error (code 255): $OUTPUT"
					Error=255
				fi
				;;
				
			*)
				# Unexpected exit code (e.g., system booted via Legacy/CSM instead of UEFI)
				echo "ERROR Unexpected mokutil status (code $Status): $OUTPUT"
				Error=1
				;;
		esac
	
	fi
	
	if [[ -n "$Error" ]]; then
		echo -e "\033[0;31mFirst phase of installing the Certificate to UEFI MOK NVRAM failed\033[0m"
		echo -e "\033[0;31mWant to use your laptop anyway? Then set Security to None in the BIOS\033[0m"
		echo
	fi

fi # if Surface
