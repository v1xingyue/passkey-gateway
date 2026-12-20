.PHONY: test android windows-docker clean

test:
	docker compose run --rm test

android:
	docker compose run --rm android-build

windows-docker:
	docker build -f docker/Dockerfile.windows -t passkey-gateway-win .
	docker run --rm -v "$(PWD)/dist/windows:C:/workspace/build/windows/x64/runner/Release" passkey-gateway-win

clean:
	rm -rf build dist
