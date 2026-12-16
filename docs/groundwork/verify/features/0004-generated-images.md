# Generated images

With an OpenAI key named in the config, a screen offered in an interview is shown on the page
as an image generated through OpenAI's image API, in place of an HTML mockup.

## What exists today

Two commands of the interview server. `generate` reads a prompt on stdin, sends it to OpenAI
with the key from the variable that `openai_api_key_env` in `docs/groundwork/config.json`
names, writes the returned image into the session and registers it with the page. `image`
does the same for a file that already exists. Both print the URL to use in the question's
Markdown. The page serves only registered images.

The key never appears as an argument, in a log or in the conversation. With no variable
named, or an empty one, `generate` refuses without opening a connection.

## How a person gets here

`setup` proposes `OPENAI_API_KEY` when it is set, and the person confirms; otherwise it asks
for the variable's name or "none". The skills are not wired to the page yet, so today the
agent runs the commands by hand during an interview.

## How an agent drives it

The suite drives `generate` against a stand-in for the API on loopback and checks the request
carried the named variable's key, that the image is served, and that nothing is sent without
a named, non-empty variable. A real call costs money, so it is proven by hand:

```
printf 'a login screen wireframe' | python3 _runtime/interview/interview.py generate --dir <dir> --size 1024x1536
```

run from a repository whose config names a variable that is set, with the printed URL shown
in a posted question.

## Known failure modes

- The model name (`gpt-image-2.6-flare`) and the request shape were checked against OpenAI's
  documentation in December 2026. A retired model makes every call fail with OpenAI's own
  error message.
- An organization that OpenAI has not verified may be refused GPT image models.
- A call takes tens of seconds; the person waits through each one.
