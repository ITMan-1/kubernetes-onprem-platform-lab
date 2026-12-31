# Every check that CI runs. `make validate` runs them all.
.PHONY: validate lint schema shell test config links

validate: lint schema shell test config links

lint:
	yamllint -s .

schema:
	kubeconform -strict -summary -ignore-missing-schemas labs/*/manifests/*.yaml

shell:
	shellcheck -x -S warning cluster-setup/scripts/*.sh cluster-setup/tests/*.sh labs/*/scripts/*.sh hack/*.sh

# The install scripts, run against stand-ins for the network and the system tools.
test:
	bash cluster-setup/tests/run.sh

# kubeadm-config.yaml agrees with inventory.env.
config:
	bash hack/check-config.sh

# Every relative link and image in the documentation resolves.
links:
	python3 hack/check-links.py
