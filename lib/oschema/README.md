# oschema

Reads the `.oschema` files of a service. `load_draft` does the same for a schema that is only shown: it does not refuse what no service could be made of.
`oschema.load(folder, service, [])` gives a `Schema`: its domains, with their types and methods.
The methods that a stored type gets by rule are there too, with `made: true`.

The code came from `blood_oschema/oschema_generator`, which still has its own copy.
A change goes in both, until the generator takes this library.
