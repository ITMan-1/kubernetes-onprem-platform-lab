.PHONY: validate lint schema shell

validate: lint schema shell

lint:
	yamllint -s .

schema:
	kubeconform -strict -summary -ignore-missing-schemas labs/*/manifests/*.yaml

shell:
	shellcheck -x -S warning cluster-setup/scripts/*.sh labs/*/scripts/*.sh
